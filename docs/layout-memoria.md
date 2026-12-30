# Layout de memória

Posição de cada campo dentro dos objetos do Unreal, como está em
[`config/MemberVariableLayout.ini`](../config/MemberVariableLayout.ini): **35 classes e 387 campos**.

> Vale para o **Palworld 1.1.1, servidor dedicado Linux, build Steam 27406539** (Unreal Engine 5.1). O layout não mudou
> entre a 1.0.5 e a 1.1.1.

**Como ler:** a posição é a distância, em bytes, do começo do objeto. Se um `UObject` está em `P`, o nome dele está em
`P + 0x18`.

**Campos na mesma posição** são normais nos que começam com `b`: o Unreal guarda até 8 deles em um byte, um por bit. O
arquivo dá só o byte.

## A diferença do Linux: `FProperty`

É o único trecho que foge do layout do Windows, e errar aqui derruba o servidor (correção 8).

| Campo | Windows | Linux |
|---|---|---|
| `FProperty::ArrayDim` | `0x38` | **`0x34`** |
| `FProperty::ElementSize` | `0x3C` | **`0x38`** |

O `FField` termina em `0x34`. O compilador do Windows arredonda o tamanho para `0x38` antes de pôr os campos da classe
filha; a ABI do Linux aproveita esses 4 bytes. Com os valores do Windows, o UE4SS lia o tamanho do elemento no lugar
errado: arrays de struct vinham com lixo e aumentar um `TArray` pelo Lua dava divisão por zero (SIGFPE).

## Índice

- **Objetos e tipos do Unreal:** [`UObjectBase`](#uobjectbase), [`UField`](#ufield), [`UStruct`](#ustruct), [`UClass`](#uclass), [`UFunction`](#ufunction), [`UEnum`](#uenum), [`UScriptStruct`](#uscriptstruct), [`UScriptStruct::ICppStructOps`](#uscriptstructicppstructops), [`UDataTable`](#udatatable)
- **Propriedades (FField e FProperty):** [`FField`](#ffield), [`FProperty`](#fproperty), [`FBoolProperty`](#fboolproperty), [`FByteProperty`](#fbyteproperty), [`FEnumProperty`](#fenumproperty), [`FObjectPropertyBase`](#fobjectpropertybase), [`FClassProperty`](#fclassproperty), [`FSoftClassProperty`](#fsoftclassproperty), [`FInterfaceProperty`](#finterfaceproperty), [`FStructProperty`](#fstructproperty), [`FArrayProperty`](#farrayproperty), [`FSetProperty`](#fsetproperty), [`FMapProperty`](#fmapproperty), [`FDelegateProperty`](#fdelegateproperty), [`FMulticastDelegateProperty`](#fmulticastdelegateproperty), [`FFieldPathProperty`](#ffieldpathproperty)
- **Mundo, atores e regras do jogo:** [`AActor`](#aactor), [`UWorld`](#uworld), [`FWorldContext`](#fworldcontext), [`AGameModeBase`](#agamemodebase), [`AGameMode`](#agamemode)
- **Jogador e tela:** [`UPlayer`](#uplayer), [`ULocalPlayer`](#ulocalplayer), [`UGameViewportClient`](#ugameviewportclient)
- **Texto e serialização:** [`FOutputDevice`](#foutputdevice), [`FArchiveState`](#farchivestate)

## Objetos e tipos do Unreal

### UObjectBase

Base de todo objeto do Unreal.

| Posição | Campo |
|---|---|
| `0x8` | `ObjectFlags` |
| `0xC` | `InternalIndex` |
| `0x10` | `ClassPrivate` |
| `0x18` | `NamePrivate` |
| `0x20` | `OuterPrivate` |

### UField

Encadeia os membros de uma classe.

| Posição | Campo |
|---|---|
| `0x28` | `Next` |

### UStruct

Tudo o que tem campos: classes, structs e funções.

| Posição | Campo |
|---|---|
| `0x40` | `SuperStruct` |
| `0x48` | `Children` |
| `0x50` | `ChildProperties` |
| `0x58` | `PropertiesSize` |
| `0x5C` | `MinAlignment` |
| `0x60` | `Script` |
| `0x70` | `PropertyLink` |
| `0x78` | `RefLink` |
| `0x80` | `DestructorLink` |
| `0x88` | `PostConstructLink` |
| `0x90` | `ScriptAndPropertyObjectReferences` |
| `0xA0` | `UnresolvedScriptProperties` |

### UClass

Uma classe do jogo.

| Posição | Campo |
|---|---|
| `0xB0` | `ClassConstructor` |
| `0xB8` | `ClassVTableHelperCtorCaller` |
| `0xC8` | `ClassUnique` |
| `0xCC` | `FirstOwnedClassRep` |
| `0xD0` | `bCooked` |
| `0xD1` | `bLayoutChanging` |
| `0xD4` | `ClassFlags` |
| `0xE0` | `ClassWithin` |
| `0xE8` | `ClassConfigName` |
| `0x100` | `NetFields` |
| `0x110` | `ClassDefaultObject` |
| `0x118` | `SparseClassData` |
| `0x120` | `SparseClassDataStruct` |
| `0x128` | `FuncMap` |
| `0x178` | `SuperFuncMap` |
| `0x1D0` | `Interfaces` |

### UFunction

Uma função que o Blueprint, a rede ou um mod pode chamar.

| Posição | Campo |
|---|---|
| `0xB0` | `FunctionFlags` |
| `0xB4` | `NumParms` |
| `0xB6` | `ParmsSize` |
| `0xB8` | `ReturnValueOffset` |
| `0xBA` | `RPCId` |
| `0xBC` | `RPCResponseId` |
| `0xC0` | `FirstPropertyToInit` |
| `0xC8` | `EventGraphFunction` |
| `0xD0` | `EventGraphCallOffset` |
| `0xD8` | `Func` |

### UEnum

Uma enumeração.

| Posição | Campo |
|---|---|
| `0x30` | `CppType` |
| `0x48` | `Names` |
| `0x58` | `CppForm` |
| `0x5C` | `EnumFlags_Internal` |
| `0x60` | `EnumDisplayNameFn` |
| `0x68` | `EnumPackage` |

### UScriptStruct

Uma struct do jogo.

| Posição | Campo |
|---|---|
| `0xB0` | `StructFlags` |
| `0xB4` | `bPrepareCppStructOpsCompleted` |
| `0xB8` | `CppStructOps` |

### UScriptStruct::ICppStructOps

Tamanho e alinhamento em C++ de uma struct.

| Posição | Campo |
|---|---|
| `0x8` | `Size` |
| `0xC` | `Alignment` |

### UDataTable

Tabela de dados do jogo.

| Posição | Campo |
|---|---|
| `0x28` | `RowStruct` |
| `0x30` | `RowMap` |
| `0x80` | `bIgnoreExtraFields`, `bIgnoreMissingFields`, `bStripFromClientBuilds` |
| `0x88` | `ImportKeyField` |

## Propriedades (FField e FProperty)

### FField

Base de toda propriedade.

| Posição | Campo |
|---|---|
| `0x8` | `ClassPrivate` |
| `0x10` | `Owner` |
| `0x20` | `Next` |
| `0x28` | `NamePrivate` |
| `0x30` | `FlagsPrivate` |

### FProperty

Uma propriedade: tamanho, posição no objeto e flags. **É a classe da correção 8.**

| Posição | Campo |
|---|---|
| `0x34` | `ArrayDim` |
| `0x38` | `ElementSize` |
| `0x40` | `PropertyFlags` |
| `0x48` | `RepIndex` |
| `0x4C` | `Offset_Internal` |
| `0x50` | `RepNotifyFunc` |
| `0x58` | `PropertyLinkNext` |
| `0x60` | `NextRef` |
| `0x68` | `DestructorLinkNext` |
| `0x70` | `PostConstructLinkNext` |

### FBoolProperty

| Posição | Campo |
|---|---|
| `0x78` | `FieldSize` |
| `0x79` | `ByteOffset` |
| `0x7A` | `ByteMask` |
| `0x7B` | `FieldMask` |

### FByteProperty

| Posição | Campo |
|---|---|
| `0x78` | `Enum` |

### FEnumProperty

| Posição | Campo |
|---|---|
| `0x78` | `UnderlyingProp` |
| `0x80` | `Enum` |

### FObjectPropertyBase

| Posição | Campo |
|---|---|
| `0x78` | `PropertyClass` |

### FClassProperty

| Posição | Campo |
|---|---|
| `0x80` | `MetaClass` |

### FSoftClassProperty

| Posição | Campo |
|---|---|
| `0x80` | `MetaClass` |

### FInterfaceProperty

| Posição | Campo |
|---|---|
| `0x78` | `InterfaceClass` |

### FStructProperty

| Posição | Campo |
|---|---|
| `0x78` | `Struct` |

### FArrayProperty

| Posição | Campo |
|---|---|
| `0x78` | `Inner` |
| `0x80` | `ArrayFlags` |

### FSetProperty

| Posição | Campo |
|---|---|
| `0x78` | `ElementProp` |

### FMapProperty

| Posição | Campo |
|---|---|
| `0x78` | `KeyProp` |
| `0x80` | `ValueProp` |
| `0xA0` | `MapFlags` |

### FDelegateProperty

| Posição | Campo |
|---|---|
| `0x78` | `SignatureFunction` |

### FMulticastDelegateProperty

| Posição | Campo |
|---|---|
| `0x78` | `SignatureFunction` |

### FFieldPathProperty

| Posição | Campo |
|---|---|
| `0x78` | `PropertyClass` |

## Mundo, atores e regras do jogo

### AActor

Tudo o que existe no mundo.

| Posição | Campo |
|---|---|
| `0x28` | `PrimaryActorTick` |
| `0x58` | `bAlwaysRelevant`, `bCallPreReplication`, `bCallPreReplicationForReplay`, `bHidden`, `bNetStartup`, `bNetTemporary`, `bOnlyRelevantToOwner`, `bReplicateMovement` |
| `0x59` | `bExchangedRoles`, `bForceNetAddressable`, `bNetLoadOnClient`, `bNetUseOwnerRelevancy`, `bRelevantForLevelBounds`, `bRelevantForNetworkReplays`, `bReplayRewindable`, `bTearOff` |
| `0x5A` | `bAllowTickBeforeBeginPlay`, `bAutoDestroyWhenFinished`, `bBlockInput`, `bCanBeDamaged`, `bCollideWhenPlacing`, `bFindCameraComponentWhenViewTarget`, `bGenerateOverlapEventsDuringLevelStreaming`, `bIgnoresOriginShifting` |
| `0x5B` | `bActorSeamlessTraveled`, `bAllowReceiveTickEventOnDedicatedServer`, `bCanBeInCluster`, `bEnableAutoLODGeneration`, `bIsEditorOnlyActor`, `bNetCheckedInitialPhysicsState`, `bReplicateUsingRegisteredSubObjectList`, `bReplicates` |
| `0x5C` | `bActorBeginningPlayFromLevelStreaming`, `bActorEnableCollision`, `bActorInitialized`, `bHasDeferredComponentRegistration`, `bHasFinishedSpawning`, `bHasRegisteredAllComponents`, `bRunningUserConstructionScript`, `bTickFunctionsRegistered` |
| `0x5D` | `ActorHasBegunPlay`, `bActorIsBeingConstructed`, `bActorIsBeingDestroyed`, `bActorWantsDestroyDuringBeginPlay`, `bAsyncPhysicsTickEnabled` |
| `0x5E` | `UpdateOverlapsMethodDuringLevelStreaming` |
| `0x5F` | `DefaultUpdateOverlapsMethodDuringLevelStreaming` |
| `0x60` | `InitialLifeSpan` |
| `0x64` | `CustomTimeDilation` |
| `0x68` | `RemoteRole` |
| `0x6C` | `RayTracingGroupId` |
| `0x70` | `AttachmentReplication` |
| `0xD0` | `ReplicatedMovement` |
| `0x140` | `Owner` |
| `0x148` | `NetDriverName` |
| `0x150` | `Role` |
| `0x151` | `NetDormancy` |
| `0x152` | `SpawnCollisionHandlingMethod` |
| `0x153` | `AutoReceiveInput` |
| `0x154` | `InputPriority` |
| `0x158` | `CreationTime` |
| `0x160` | `InputComponent` |
| `0x168` | `NetCullDistanceSquared` |
| `0x16C` | `NetTag` |
| `0x170` | `NetUpdateFrequency` |
| `0x174` | `MinNetUpdateFrequency` |
| `0x178` | `NetPriority` |
| `0x17C` | `LastRenderTime` |
| `0x188` | `Children` |
| `0x198` | `RootComponent` |
| `0x1A0` | `TimerHandle_LifeSpanExpired` |
| `0x1A8` | `Layers` |
| `0x1B8` | `ParentComponent` |
| `0x1C0` | `Tags` |
| `0x1D0` | `OnTakeAnyDamage` |
| `0x1D1` | `OnTakePointDamage` |
| `0x1D2` | `OnTakeRadialDamage` |
| `0x1D3` | `OnActorBeginOverlap` |
| `0x1D4` | `OnActorEndOverlap` |
| `0x1D5` | `OnBeginCursorOver` |
| `0x1D6` | `OnEndCursorOver` |
| `0x1D7` | `OnClicked` |
| `0x1D8` | `OnReleased` |
| `0x1D9` | `OnInputTouchBegin` |
| `0x1DA` | `OnInputTouchEnd` |
| `0x1DB` | `OnInputTouchEnter` |
| `0x1DC` | `OnInputTouchLeave` |
| `0x1DD` | `OnActorHit` |
| `0x1DE` | `OnDestroyed` |
| `0x1DF` | `OnEndPlay` |
| `0x1E0` | `ReplicatedSubObjects` |
| `0x1F0` | `ReplicatedComponentsInfo` |
| `0x280` | `DetachFence` |

### UWorld

O mundo carregado.

| Posição | Campo |
|---|---|
| `0x68` | `ExtraReferencedObjects` |
| `0x78` | `PerModuleDataObjects` |
| `0xC8` | `StreamingLevelsPrefix` |
| `0x108` | `bAllowDeferredPhysicsStateCreation` |
| `0x130` | `LastRenderTime` |
| `0x13B` | `bInTick`, `bIsBuilt`, `bIsLevelStreamingFrozen`, `bIsWorldInitialized`, `bPostTickComponentUpdate`, `bTickNewlySpawned`, `bTriggerPostLoadMap`, `bWorldWasLoadedThisTick` |
| `0x13C` | `bActorsInitialized`, `bAggressiveLOD`, `bDoDelayedUpdateCullDistanceVolumes`, `bDropDetail`, `bIsDefaultLevel`, `bIsRunningConstructionScript`, `bRequestedBlockOnAsyncLoading`, `bShouldSimulatePhysics` |
| `0x13D` | `bBegunPlay`, `bDebugPauseExecution`, `bIsTearingDown`, `bKismetScriptError`, `bMatchStarted`, `bPlayersOnly`, `bPlayersOnlyPending`, `bStartup` |
| `0x13E` | `bAllowAudioPlayback`, `bAreConstraintsDirty`, `bIsCameraMoveableWhenPaused`, `bRequiresHitProxies`, `bShouldForceUnloadStreamingLevels`, `bShouldForceVisibleStreamingLevels`, `bShouldTick`, `bStreamingDataDirty` |
| `0x13F` | `bHasEverBeenInitialized`, `bMaterialParameterCollectionInstanceNeedsDeferredUpdate` |
| `0x140` | `IsInBlockTillLevelStreamingCompleted` |
| `0x144` | `BlockTillLevelStreamingCompletedEpoch` |
| `0x150` | `AuthorityGameMode` |
| `0x190` | `ActiveLevelCollectionIndex` |
| `0x258` | `LWILastAssignedUID` |
| `0x448` | `BuildStreamingDataTimer` |
| `0x618` | `PlayerNum` |
| `0x61C` | `StreamingVolumeUpdateDelay` |
| `0x658` | `LastTimeUnbuiltLightingWasEncountered` |
| `0x660` | `TimeSeconds` |
| `0x668` | `UnpausedTimeSeconds` |
| `0x670` | `RealTimeSeconds` |
| `0x678` | `AudioTimeSeconds` |
| `0x680` | `DeltaRealTimeSeconds` |
| `0x684` | `DeltaTimeSeconds` |
| `0x688` | `PauseDelay` |
| `0x6C0` | `NextSwitchCountdown` |
| `0x6DA` | `NumStreamingLevelsBeingLoaded` |
| `0x6E0` | `NextURL` |
| `0x6F0` | `PreparingLevelNames` |
| `0x700` | `CommittedPersistentLevelName` |
| `0x708` | `bMarkedObjectsPendingKill` |
| `0x70C` | `CleanupWorldTag` |

### FWorldContext

Contexto de um mundo (viagem entre mapas, rede).

| Posição | Campo |
|---|---|
| `0xA0` | `ContextHandle` |
| `0xA8` | `TravelURL` |
| `0xB8` | `TravelType` |
| `0x1A8` | `LevelsToLoadForPendingMapChange` |
| `0x1C8` | `PendingMapChangeFailureDescription` |
| `0x1D8` | `bShouldCommitPendingMapChange` |
| `0x200` | `GameViewport` |
| `0x220` | `PIEInstance` |
| `0x228` | `PIEPrefix` |
| `0x23C` | `RunAsDedicated` |
| `0x23D` | `bWaitingOnOnlineSubsystem` |
| `0x23E` | `bIsPrimaryPIEInstance` |
| `0x240` | `AudioDeviceID` |
| `0x248` | `CustomDescription` |
| `0x258` | `PIEFixedTickSeconds` |
| `0x25C` | `PIEAccumulatedTickSeconds` |
| `0x2B0` | `ExternalReferences` |
| `0x2C0` | `ThisCurrentWorld` |

### AGameModeBase

Regras da partida.

| Posição | Campo |
|---|---|
| `0x290` | `OptionsString` |
| `0x2A0` | `GameSessionClass` |
| `0x2B8` | `PlayerStateClass` |
| `0x2C0` | `HUDClass` |
| `0x2D0` | `SpectatorClass` |
| `0x2E0` | `ServerStatReplicatorClass` |
| `0x2E8` | `GameSession` |
| `0x2F8` | `ServerStatReplicator` |
| `0x300` | `DefaultPlayerName` |
| `0x318` | `bPauseable`, `bStartPlayersAsSpectators`, `bUseSeamlessTravel` |

### AGameMode

Regras da partida, com estado e contagem de jogadores.

| Posição | Campo |
|---|---|
| `0x330` | `MatchState` |
| `0x338` | `bDelayedStart` |
| `0x33C` | `NumSpectators` |
| `0x340` | `NumPlayers` |
| `0x344` | `NumBots` |
| `0x348` | `MinRespawnDelay` |
| `0x34C` | `NumTravellingPlayers` |
| `0x350` | `EngineMessageClass` |
| `0x358` | `InactivePlayerArray` |
| `0x368` | `InactivePlayerStateLifeSpan` |
| `0x36C` | `MaxInactivePlayers` |
| `0x370` | `bHandleDedicatedServerReplays` |

## Jogador e tela

### UPlayer

Um jogador.

| Posição | Campo |
|---|---|
| `0x38` | `CurrentNetSpeed` |
| `0x3C` | `ConfiguredInternetSpeed` |
| `0x40` | `ConfiguredLanSpeed` |

### ULocalPlayer

Jogador local. Quase sem uso num servidor dedicado.

| Posição | Campo |
|---|---|
| `0x48` | `CachedUniqueNetId` |
| `0x78` | `ViewportClient` |
| `0xB8` | `AspectRatioAxisConstraint` |
| `0xC8` | `bSentSplitJoin` |
| `0xE0` | `ControllerId` |
| `0x100` | `PlatformUserId` |
| `0x1E0` | `SlateOperations` |

### UGameViewportClient

Janela do jogo. Sem uso num servidor dedicado.

| Posição | Campo |
|---|---|
| `0x40` | `ViewportConsole` |
| `0x48` | `DebugProperties` |
| `0x58` | `SplitscreenInfo` |
| `0x68` | `MaxSplitscreenPlayers` |
| `0x6C` | `bDisableWorldRendering`, `bIsPlayInEditorViewport`, `bShowTitleSafeZone` |
| `0x70` | `ActiveSplitscreenType` |
| `0x78` | `World` |
| `0x88` | `bSuppressTransitionMessage` |
| `0xB0` | `ViewModeIndex` |
| `0xB8` | `EngineShowFlags` |
| `0xE8` | `Viewport` |
| `0xF0` | `ViewportFrame` |
| `0xF8` | `AudioDeviceHandle` |
| `0xFC` | `bHasAudioFocus` |
| `0x100` | `Window` |
| `0x110` | `ViewportOverlayWidget` |
| `0x120` | `GameLayerManagerPtr` |
| `0x130` | `CurrentBufferVisualizationMode` |
| `0x138` | `CurrentNaniteVisualizationMode` |
| `0x140` | `CurrentLumenVisualizationMode` |
| `0x148` | `CurrentVirtualShadowMapVisualizationMode` |
| `0x150` | `HighResScreenshotDialog` |
| `0x160` | `HardwareCursorCache` |
| `0x1B0` | `HardwareCursors` |
| `0x200` | `CursorWidgets` |
| `0x250` | `bUseSoftwareCursorWidgets` |
| `0x388` | `StatUnitData` |
| `0x390` | `StatHitchesData` |
| `0x398` | `bDisableSplitScreenOverride` |
| `0x399` | `bIgnoreInput` |
| `0x39A` | `MouseCaptureMode` |
| `0x39B` | `bHideCursorDuringCapture` |
| `0x39C` | `MouseLockMode` |
| `0x39D` | `bIsMouseOverClient` |

## Texto e serialização

### FOutputDevice

Destino de texto (log e respostas de comando).

| Posição | Campo |
|---|---|
| `0x8` | `bSuppressEventTag` |
| `0x9` | `bAutoEmitLineTerminator` |

### FArchiveState

Estado de leitura e gravação de dados.

| Posição | Campo |
|---|---|
| `0x28` | `ArForceUnicode`, `ArIsLoading`, `ArIsLoadingFromCookedPackage`, `ArIsSaving`, `ArIsTextFormat`, `ArIsTransacting`, `ArUseUnversionedPropertySerialization`, `ArWantBinaryPropertySerialization` |
| `0x29` | `ArContainsCode`, `ArContainsMap`, `ArForceByteSwapping`, `ArIsCriticalError`, `ArIsError`, `ArIsPersistent`, `ArRequiresLocalizationGather`, `ArShouldSkipCompilingAssets` |
| `0x2A` | `ArAllowLazyLoading`, `ArIgnoreArchetypeRef`, `ArIgnoreClassGeneratedByRef`, `ArIgnoreClassRef`, `ArIgnoreOuterRef`, `ArIsObjectReferenceCollector`, `ArNoDelta`, `ArNoIntraPropertyDelta` |
| `0x2B` | `ArIsCountingMemory`, `ArIsFilterEditorOnly`, `ArIsModifyingWeakAndStrongReferences`, `ArIsNetArchive`, `ArIsSaveGame`, `ArShouldSkipBulkData`, `ArUseCustomPropertyList` |
| `0x2C` | `ArSerializingDefaults` |
| `0x30` | `ArPortFlags` |
| `0x38` | `ArMaxSerializeSize` |
| `0x40` | `ArUEVer` |
| `0x48` | `ArLicenseeUEVer` |
| `0x4C` | `ArEngineVer` |
| `0x58` | `ArEngineNetVer` |
| `0x5C` | `ArGameNetVer` |
| `0x60` | `CustomVersionContainer` |
| `0x68` | `ArCustomPropertyList` |
| `0x78` | `SerializedProperty` |
| `0x88` | `bCustomVersionsAreReset` |
| `0x90` | `NextProxy` |
