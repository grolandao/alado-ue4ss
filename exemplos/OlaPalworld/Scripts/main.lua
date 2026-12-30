-- OlaPalworld: mod de exemplo em Lua, só no servidor. Explicação em docs/guia-de-mods.md
--
--   !ola         responde só para quem digitou
--   !jogadores   diz quantos estão conectados

local PREFIXO = "!"

local function registrar(texto, ...)
    print("[OlaPalworld] " .. string.format(texto, ...) .. "\n")
end

-- O GameState vive a partida inteira: procura uma vez (a busca é cara) e guarda.
local guardado = nil
local function estadoDoJogo()
    if not (guardado and guardado:IsValid()) then guardado = FindFirstOf("PalGameStateInGame") end
    return guardado and guardado:IsValid() and guardado or nil
end

-- Lista que o próprio jogo mantém: barata. Nunca use FindAllOf para isto.
local function jogadores()
    local lista, gs = {}, estadoDoJogo()
    if not gs then return lista end
    local todos = gs.PlayerArray
    for i = 1, #todos do
        local ps = todos[i]
        if ps and ps:IsValid() then lista[#lista + 1] = ps end
    end
    return lista
end

-- Aviso no canto da tela, só para este jogador.
local function avisar(pc, texto)
    if not (pc and pc:IsValid()) then return end -- saiu do servidor
    local ps = pc.PlayerState
    if not (ps and ps:IsValid() and ps.bIsCompleteLoadInitWorldPartition_InServer) then return end -- ainda carregando
    pc:SendLog_ToClient(2, 1, FName(texto), {})
end

local comandos = {}

comandos.ola = function(pc)
    avisar(pc, "Olá, " .. pc.PlayerState.PlayerNamePrivate:ToString() .. "!")
end

comandos.jogadores = function(pc)
    avisar(pc, "Conectados: " .. #jogadores())
end

-- O gancho roda na thread do jogo, a cada mensagem do chat. Os parâmetros vêm embrulhados: use :get().
RegisterHook("/Script/Pal.PalPlayerController:EnterChat_Receive", function(contexto, mensagem)
    local ok, erro = pcall(function()
        local texto = mensagem:get():ToString()
        if texto:sub(1, #PREFIXO) ~= PREFIXO then return end
        local nome = texto:sub(#PREFIXO + 1):match("^%S+")
        local comando = nome and comandos[nome:lower()]
        if not comando then return end
        registrar("comando %s", nome)
        comando(contexto:get())
    end)
    if not ok then registrar("ERRO: %s", tostring(erro)) end
end)

registrar("carregado")
