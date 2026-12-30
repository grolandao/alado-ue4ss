// OlaNativo: mod completo só em C++, sem nenhum arquivo Lua. Explicação em docs/guia-de-mods.md
//
//   !ola         responde só para quem digitou
//   !jogadores   diz quantos estão conectados
//   fuga de emergência do menu ESC: bloqueada se bloquear_fuga = 1 no config.ini
//
// Em C++ não existe pcall: um ponteiro errado derruba o servidor. Por isso tudo aqui segue três regras:
//   1. nenhuma posição de campo escrita à mão: todas são perguntadas ao jogo na partida, pelo nome;
//   2. faltou uma função ou um campo, o gancho não é instalado e o log diz qual foi;
//   3. nenhum objeto do jogo é guardado sem conferir, a cada uso, se ainda existe.

#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <map>
#include <string>

#include <dlfcn.h>

#include <DynamicOutput/DynamicOutput.hpp>
#include <Helpers/String.hpp>
#include <Mod/CppUserModBase.hpp>
#include <Unreal/CoreUObject/UObject/Class.hpp>
#include <Unreal/FProperty.hpp>
#include <Unreal/NameTypes.hpp>
#include <Unreal/Property/FBoolProperty.hpp>
#include <Unreal/UFunctionStructs.hpp>
#include <Unreal/UObject.hpp>
#include <Unreal/UObjectArray.hpp>
#include <Unreal/UObjectGlobals.hpp>

using namespace RC;
using namespace RC::Unreal;

namespace
{
    // --- Log e configuração ---------------------------------------------------------------------------

    void registrar(const std::string& texto)
    {
        Output::send(STR("[OlaNativo] {}\n"), ensure_str(texto));
    }

    struct Config
    {
        std::u16string prefixo = u"!";
        std::u16string saudacao = u"Olá, {nome}! Este servidor usa um mod em C++.";
        bool esconder_comandos = true;
        bool bloquear_fuga = false;
    } g_config;

    std::string aparar(const std::string& s)
    {
        const auto a = s.find_first_not_of(" \t\r");
        return a == std::string::npos ? "" : s.substr(a, s.find_last_not_of(" \t\r") - a + 1);
    }

    // A pasta do mod: este código está em Mods/OlaNativo/libs/main.so
    std::filesystem::path pasta_do_mod()
    {
        Dl_info info{};
        if (!dladdr(reinterpret_cast<void*>(&pasta_do_mod), &info) || !info.dli_fname) return {};
        return std::filesystem::path(info.dli_fname).parent_path().parent_path();
    }

    void ler_config()
    {
        std::ifstream arquivo(pasta_do_mod() / "config.ini");
        if (!arquivo)
        {
            registrar("sem config.ini: usando os valores padrão");
            return;
        }
        std::map<std::string, std::string> v;
        for (std::string linha; std::getline(arquivo, linha);)
        {
            linha = aparar(linha);
            const auto igual = linha.find('=');
            if (linha.empty() || linha[0] == ';' || igual == std::string::npos) continue;
            v[aparar(linha.substr(0, igual))] = aparar(linha.substr(igual + 1));
        }
        if (!v["prefixo"].empty()) g_config.prefixo = ensure_str(v["prefixo"]);
        if (!v["saudacao"].empty()) g_config.saudacao = ensure_str(v["saudacao"]);
        if (!v["esconder_comandos"].empty()) g_config.esconder_comandos = v["esconder_comandos"] == "1";
        if (!v["bloquear_fuga"].empty()) g_config.bloquear_fuga = v["bloquear_fuga"] == "1";
        registrar("config.ini lido: bloquear_fuga=" + std::to_string(g_config.bloquear_fuga));
    }

    // --- Leitura da memória do jogo -------------------------------------------------------------------

    // Como o Unreal guarda um FString e um TArray: ponteiro, quantidade e capacidade.
    struct Lista
    {
        void* dados;
        int32_t quantos;
        int32_t cabem;
    };

    template <typename T>
    T& campo(void* base, int32_t posicao)
    {
        return *reinterpret_cast<T*>(static_cast<uint8_t*>(base) + posicao);
    }

    // O objeto ainda está na lista de objetos vivos do jogo, na mesma vaga?
    bool na_vaga(const UObject* objeto, int32_t vaga)
    {
        if (!objeto || vaga < 0 || vaga >= FUObjectArray::GetNumElements()) return false;
        FUObjectItem* item = FUObjectArray::IndexToObject(vaga);
        return item && item->GetUObject() == objeto && FUObjectArray::IsValid(item, false);
    }

    // Para ponteiros recém-lidos de um campo do jogo.
    bool vivo(UObject* objeto)
    {
        return objeto && na_vaga(objeto, objeto->GetInternalIndex());
    }

    std::u16string texto_de(const Lista& s)
    {
        if (!s.dados || s.quantos <= 1 || s.quantos > 1024) return {}; // quantos inclui o zero do fim
        return {static_cast<const char16_t*>(s.dados), static_cast<size_t>(s.quantos - 1)};
    }

    // --- O que o mod precisa achar no jogo ------------------------------------------------------------

    template <typename T>
    T* achar(const CharType* caminho)
    {
        T* objeto = UObjectGlobals::StaticFindObject<T*>(nullptr, nullptr, caminho);
        if (!objeto) registrar("não achei " + to_string(StringType(caminho)));
        return objeto;
    }

    // Posição de um campo ou parâmetro, pelo nome; -1 se não existe.
    int32_t posicao(UStruct* dono, const CharType* nome)
    {
        FProperty* p = dono ? dono->GetPropertyByNameInChain(nome) : nullptr;
        if (!p) registrar("não achei o campo " + to_string(StringType(nome)));
        return p ? p->GetOffset_Internal() : -1;
    }

    struct Jogo
    {
        int32_t chat_mensagem = -1;      // EnterChat_Receive: parâmetro Message
        int32_t controle_estado = -1;    // Controller.PlayerState
        int32_t estado_nome = -1;        // PlayerState.PlayerNamePrivate
        int32_t mundo_jogadores = -1;    // GameStateBase.PlayerArray
        FBoolProperty* carregou = nullptr; // PalPlayerState.bIsCompleteLoadInitWorldPartition_InServer
        UFunction* avisar = nullptr;     // PalPlayerController:SendLog_ToClient e os parâmetros dela
        int32_t avisar_prioridade = -1, avisar_categoria = -1, avisar_texto = -1;

        bool procurar(UFunction* chat)
        {
            auto* controle = achar<UClass>(STR("/Script/Engine.Controller"));
            auto* estado = achar<UClass>(STR("/Script/Pal.PalPlayerState"));
            auto* mundo = achar<UClass>(STR("/Script/Engine.GameStateBase"));
            avisar = achar<UFunction>(STR("/Script/Pal.PalPlayerController:SendLog_ToClient"));
            if (!chat || !controle || !estado || !mundo || !avisar) return false;

            chat_mensagem = posicao(chat, STR("Message"));
            controle_estado = posicao(controle, STR("PlayerState"));
            estado_nome = posicao(estado, STR("PlayerNamePrivate"));
            mundo_jogadores = posicao(mundo, STR("PlayerArray"));
            carregou = CastField<FBoolProperty>(estado->GetPropertyByNameInChain(STR("bIsCompleteLoadInitWorldPartition_InServer")));
            avisar_prioridade = posicao(avisar, STR("Priority"));
            avisar_categoria = posicao(avisar, STR("TextCategory"));
            avisar_texto = posicao(avisar, STR("TextId"));
            return chat_mensagem >= 0 && controle_estado >= 0 && estado_nome >= 0 && mundo_jogadores >= 0 && carregou &&
                   avisar_prioridade >= 0 && avisar_categoria >= 0 && avisar_texto >= 0 && avisar->GetStructureSize() <= 256;
        }
    } g_jogo;

    // --- Ganchos ----------------------------------------------------------------------------------------

    // Troca o código nativo de uma UFunction pelo nosso e guarda o original.
    struct Gancho
    {
        UFunction* funcao = nullptr;
        FNativeFuncPtr original = nullptr;
        FNativeFuncPtr nosso = nullptr;

        bool instalar(UFunction* f, FNativeFuncPtr novo)
        {
            if (!f || !f->HasAnyFunctionFlags(EFunctionFlags::FUNC_Native)) return false;
            funcao = f;
            nosso = novo;
            original = f->GetFuncPtr();
            f->SetFuncPtr(novo);
            return true;
        }

        void desfazer() // só se ninguém trocou depois de nós
        {
            if (funcao && funcao->GetFuncPtr() == nosso) funcao->SetFuncPtr(original);
            funcao = nullptr;
        }
    } g_chat, g_fuga;

    // --- Comandos ---------------------------------------------------------------------------------------

    // Aviso no canto da tela, só para este jogador.
    void avisar(UObject* controle, UObject* estado, const std::u16string& texto)
    {
        if (!g_jogo.carregou->GetPropertyValueInContainer(estado)) return; // o cliente ainda está carregando o mundo
        alignas(16) uint8_t parametros[256]{};
        parametros[g_jogo.avisar_prioridade] = 2;
        parametros[g_jogo.avisar_categoria] = 1;
        campo<FName>(parametros, g_jogo.avisar_texto) = FName(texto.c_str(), FNAME_Add);
        controle->ProcessEvent(g_jogo.avisar, parametros);
    }

    int conectados()
    {
        // O GameState dura a partida inteira; achar custa caro, então guarda e confere a vaga antes de usar.
        static UObject* mundo = nullptr;
        static int32_t vaga = -1;
        if (!na_vaga(mundo, vaga))
        {
            mundo = UObjectGlobals::FindFirstOf(STR("PalGameStateInGame"));
            vaga = mundo ? mundo->GetInternalIndex() : -1;
        }
        return mundo ? campo<Lista>(mundo, g_jogo.mundo_jogadores).quantos : 0;
    }

    // Devolve true se o texto era um comando nosso.
    bool comando(UObject* controle, const std::u16string& texto)
    {
        const auto& prefixo = g_config.prefixo;
        if (texto.compare(0, prefixo.size(), prefixo) != 0) return false;
        const std::u16string nome = texto.substr(prefixo.size(), texto.find(u' ') - prefixo.size());
        if (nome != u"ola" && nome != u"jogadores") return false;

        UObject* estado = campo<UObject*>(controle, g_jogo.controle_estado);
        if (!vivo(estado)) return true;
        registrar("comando " + to_string(nome));

        if (nome == u"ola")
        {
            std::u16string resposta = g_config.saudacao;
            if (const auto onde = resposta.find(u"{nome}"); onde != std::u16string::npos)
                resposta.replace(onde, 6, texto_de(campo<Lista>(estado, g_jogo.estado_nome)));
            avisar(controle, estado, resposta);
        }
        else
        {
            avisar(controle, estado, u"Conectados: " + ensure_str(std::to_string(conectados())));
        }
        return true;
    }

    // --- O que roda no lugar das funções do jogo --------------------------------------------------------
    //
    // Stack.Code() nulo: a chamada veio da rede, e os parâmetros já estão em Stack.Locals().
    // Se não é nulo, veio de um Blueprint: não mexemos, só passamos adiante.
    // Não chamar o original é o que cancela.

    void no_chat(UObject* controle, FFrame& Stack, void* RESULT_DECL)
    {
        bool era_comando = false;
        if (Stack.Code() == nullptr)
        {
            try // uma exceção que escapasse daqui para o jogo derrubaria o servidor
            {
                era_comando = comando(controle, texto_de(campo<Lista>(Stack.Locals(), g_jogo.chat_mensagem)));
            }
            catch (const std::exception& erro)
            {
                registrar(std::string("ERRO no chat: ") + erro.what());
            }
        }
        if (era_comando && g_config.esconder_comandos) return;
        g_chat.original(controle, Stack, RESULT_DECL);
    }

    void na_fuga(UObject* controle, FFrame& Stack, void* RESULT_DECL)
    {
        if (Stack.Code() == nullptr)
        {
            registrar("fuga de emergência bloqueada");
            return;
        }
        g_fuga.original(controle, Stack, RESULT_DECL);
    }

    // --- Endereço fixo, só para mostrar ------------------------------------------------------------------

    // Lê a quantidade de objetos do jogo por dois caminhos. Endereço só vale no build para o qual foi achado:
    // antes de usar, confere se o executável é o do Palworld 1.1.1, build 27406539 (docs/enderecos.md).
    void comparar_endereco()
    {
        constexpr uintptr_t GUOBJECTARRAY = 0xc308238;
        constexpr uintptr_t QUANTOS = 0x24;
        constexpr uintmax_t TAMANHO_DO_EXECUTAVEL = 198264280;

        std::error_code erro;
        const auto executavel = std::filesystem::read_symlink("/proc/self/exe", erro);
        if (erro || std::filesystem::file_size(executavel, erro) != TAMANHO_DO_EXECUTAVEL || erro)
        {
            registrar("outra versão do Palworld: não leio endereço fixo");
            return;
        }
        registrar("objetos no jogo: api=" + std::to_string(FUObjectArray::GetNumElements()) +
                  " endereco=" + std::to_string(*reinterpret_cast<const int32_t*>(GUOBJECTARRAY + QUANTOS)));
    }
}

class OlaNativo : public CppUserModBase
{
  public:
    OlaNativo()
    {
        ModName = STR("OlaNativo");
        ModVersion = STR("1.0.0");
        ModDescription = STR("Exemplo de mod completo em C++ para o alado-ue4ss");
        ModAuthors = STR("Dominio Alado");
    }

    ~OlaNativo() override
    {
        g_chat.desfazer();
        g_fuga.desfazer();
    }

    // O Unreal está pronto. Antes daqui nada do jogo pode ser usado.
    auto on_unreal_init() -> void override
    {
        try
        {
            ler_config();
            comparar_endereco();

            auto* chat = achar<UFunction>(STR("/Script/Pal.PalPlayerController:EnterChat_Receive"));
            const bool chat_ok = g_jogo.procurar(chat) && g_chat.instalar(chat, &no_chat);
            registrar(chat_ok ? "comandos do chat ligados" : "comandos do chat DESLIGADOS");

            if (g_config.bloquear_fuga)
            {
                const bool fuga_ok = g_fuga.instalar(achar<UFunction>(STR("/Script/Pal.PalPlayerController:SelfKillPlayer")), &na_fuga);
                registrar(fuga_ok ? "bloqueio da fuga ligado" : "bloqueio da fuga DESLIGADO");
            }
        }
        catch (const std::exception& erro)
        {
            registrar(std::string("ERRO ao iniciar: ") + erro.what());
        }
    }
};

extern "C"
{
    __attribute__((visibility("default"))) CppUserModBase* start_mod()
    {
        return new OlaNativo();
    }

    __attribute__((visibility("default"))) void uninstall_mod(CppUserModBase* mod)
    {
        delete mod;
    }
}
