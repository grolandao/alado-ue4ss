-- ListarClasses: grava em classes.txt as classes, funções e campos do Palworld. Só no servidor de TESTE:
-- o jogo fica parado enquanto o arquivo é escrito. Explicação em docs/guia-de-mods.md
--
-- Formato:
--   PalPlayerState : PlayerState
--     0x06E0 IntProperty PvPItemCount                       campo: posição, tipo e nome
--     fn EnterChat_Receive(Message:StrProperty, ...)        função e parâmetros, na ordem

local ESPERA = 60000                 -- ms depois de o mod carregar
local FILTRO = "^Class /Script/Pal%." -- troque para "^Class /Script/" para ver também as da Unreal

local pasta = debug.getinfo(1, "S").source:match("^@(.*)[/\\]Scripts[/\\]")

local function gravar()
    local classes = {}
    ForEachUObject(function(objeto) -- passa por tudo que existe no jogo; FindAllOf("Class") não traz as nativas
        if objeto:IsClass() and objeto:GetFullName():match(FILTRO) then
            classes[#classes + 1] = { nome = objeto:GetFName():ToString(), caminho = objeto:GetFullName():match("%s(.+)$") }
        end
    end)
    table.sort(classes, function(a, b) return a.nome < b.nome end)

    local arquivo = assert(io.open(pasta .. "/classes.txt", "w"))
    for _, c in ipairs(classes) do
        c.classe = StaticFindObject(c.caminho)
        local mae = c.classe:GetSuperStruct()
        arquivo:write(c.nome, " : ", mae and mae:IsValid() and mae:GetFName():ToString() or "-", "\n")
        c.classe:ForEachProperty(function(campo)
            arquivo:write(string.format("  0x%04X %s %s\n", campo:GetOffset_Internal(),
                campo:GetClass():GetFName():ToString(), campo:GetFName():ToString()))
        end)
        c.classe:ForEachFunction(function(funcao)
            local parametros = {}
            funcao:ForEachProperty(function(p)
                parametros[#parametros + 1] = p:GetFName():ToString() .. ":" .. p:GetClass():GetFName():ToString()
            end)
            arquivo:write("  fn ", funcao:GetFName():ToString(), "(", table.concat(parametros, ", "), ")\n")
        end)
        arquivo:write("\n")
    end
    arquivo:close()
    return #classes
end

local rodou = false
LoopAsync(ESPERA, function()
    if not rodou then
        rodou = true
        ExecuteInGameThread(function()
            local ok, r = pcall(gravar)
            print("[ListarClasses] " .. (ok and (r .. " classes em " .. pasta .. "/classes.txt") or ("ERRO: " .. tostring(r))) .. "\n")
        end)
    end
    return true -- true encerra o laço
end)
