#include <sourcemod>
#include <sdktools>
#include <clientprefs>

#pragma semicolon 1
#pragma newdecls required

public Plugin myinfo =
{
    name = "单机 Bot 锁头",
    author = "OpenAI",
    description = "仅限单机 Bot 对局使用的锁头练习插件",
    version = "1.6.0",
    url = ""
};

bool g_HeadlockEnabled[MAXPLAYERS + 1];
bool g_HasAnnounced[MAXPLAYERS + 1];
bool g_GuardWarned[MAXPLAYERS + 1];
bool g_ManualChoice[MAXPLAYERS + 1];
float g_ManualAimUntil[MAXPLAYERS + 1];
int g_TriggerTarget[MAXPLAYERS + 1];
float g_TriggerReadyAt[MAXPLAYERS + 1];
bool g_TriggerReleasePending[MAXPLAYERS + 1];
bool g_TriggerHasFired[MAXPLAYERS + 1];
int g_AimTarget[MAXPLAYERS + 1];
int g_RandomHitboxChoice[MAXPLAYERS + 1];
int g_TargetSequence[MAXPLAYERS + 1];
float g_NextTargetAcquireAt[MAXPLAYERS + 1];

ConVar g_CvarEnable;
ConVar g_CvarAutoEnable;
ConVar g_CvarFov;
ConVar g_CvarSmooth;
ConVar g_CvarActivation;
ConVar g_CvarVisibleOnly;
ConVar g_CvarRecoilCompensation;
ConVar g_CvarRadarReveal;
ConVar g_CvarManualOverrideTime;
ConVar g_CvarTriggerEnable;
ConVar g_CvarTriggerDelay;
ConVar g_CvarTriggerMode;
ConVar g_CvarTriggerWeaponFilter;
ConVar g_CvarTargetSwitchDelay;
ConVar g_CvarAimHitbox;
ConVar g_CvarTargetSelection;
ConVar g_CvarWeaponRecoilScale;
ConVar g_CvarTeammatesAreEnemies;
Cookie g_CustomPresetCookie;

public void OnPluginStart()
{
    if (GetEngineVersion() != Engine_CSGO)
    {
        SetFailState("单机 Bot 锁头仅支持旧版 CS:GO（Source 1）。");
    }

    g_CvarEnable = CreateConVar(
        "sm_bot_headlock_enable",
        "1",
        "单机 Bot 锁头总开关。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        1.0
    );

    g_CvarAutoEnable = CreateConVar(
        "sm_bot_headlock_auto_enable",
        "0",
        "为唯一的真人玩家自动开启锁头。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        1.0
    );

    g_CvarFov = CreateConVar(
        "sm_bot_headlock_fov",
        "360.0",
        "最大锁定范围，单位为度。",
        FCVAR_NOTIFY,
        true,
        1.0,
        true,
        360.0
    );

    g_CvarSmooth = CreateConVar(
        "sm_bot_headlock_smooth",
        "1.0",
        "锁定平滑度：1.0 为瞬间锁定，数值越大移动越慢。",
        FCVAR_NOTIFY,
        true,
        1.0,
        true,
        30.0
    );

    g_CvarActivation = CreateConVar(
        "sm_bot_headlock_activation",
        "1",
        "触发方式：0=始终跟随，1=按住左键，2=按住右键。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        2.0
    );

    g_CvarVisibleOnly = CreateConVar(
        "sm_bot_headlock_visible_only",
        "1",
        "只锁定玩家直接可见的 Bot。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        1.0
    );

    g_CvarRecoilCompensation = CreateConVar(
        "sm_bot_headlock_recoil_compensation",
        "0",
        "计算锁定角度时补偿 CS:GO 后坐力。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        1.0
    );

    g_CvarRadarReveal = CreateConVar(
        "sm_bot_headlock_radar",
        "0",
        "在雷达上持续显示墙后的敌方 Bot。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        1.0
    );

    g_CvarManualOverrideTime = CreateConVar(
        "sm_bot_headlock_manual_override_time",
        "0.35",
        "始终跟随模式中，移动鼠标后暂停自动锁定的秒数。",
        FCVAR_NOTIFY,
        true,
        0.05,
        true,
        2.0
    );

    g_CvarTriggerEnable = CreateConVar(
        "sm_bot_headlock_trigger",
        "0",
        "准星指向敌方 Bot 时自动开火。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        1.0
    );

    g_CvarTriggerDelay = CreateConVar(
        "sm_bot_headlock_trigger_delay",
        "0.08",
        "自动扳机发现新目标后的反应延迟，单位为秒。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        1.0
    );

    g_CvarTriggerMode = CreateConVar(
        "sm_bot_headlock_trigger_mode",
        "0",
        "自动扳机模式：0=单发，1=连续。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        1.0
    );

    g_CvarTriggerWeaponFilter = CreateConVar(
        "sm_bot_headlock_trigger_weapons",
        "0",
        "自动扳机武器范围：0=全部枪械，1=仅手枪，2=仅狙击枪，3=仅主武器。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        3.0
    );

    g_CvarTargetSwitchDelay = CreateConVar(
        "sm_bot_headlock_switch_delay",
        "0.15",
        "当前目标失效后，等待多少秒再锁定下一个目标。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        2.0
    );

    g_CvarAimHitbox = CreateConVar(
        "sm_bot_headlock_hitbox",
        "0",
        "击打部位：0=头部，1=胸部，2=随机。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        2.0
    );

    g_CvarTargetSelection = CreateConVar(
        "sm_bot_headlock_target_selection",
        "0",
        "目标选择：0=准星最近，1=距离最近，2=随机。",
        FCVAR_NOTIFY,
        true,
        0.0,
        true,
        2.0
    );

    g_CvarWeaponRecoilScale = FindConVar("weapon_recoil_scale");
    g_CvarTeammatesAreEnemies = FindConVar("mp_teammates_are_enemies");

    RegConsoleCmd("sm_botlock", Command_ToggleHeadlock, "切换单机 Bot 锁头开关。");
    RegConsoleCmd("sm_botlock_on", Command_EnableHeadlock, "开启单机 Bot 锁头。");
    RegConsoleCmd("sm_botlock_off", Command_DisableHeadlock, "关闭单机 Bot 锁头。");
    RegConsoleCmd("sm_botlock_status", Command_HeadlockStatus, "显示锁头设置。");
    RegConsoleCmd("sm_botmenu", Command_OpenMenu, "打开锁头设置菜单。");
    RegConsoleCmd("sm_botrange", Command_SetRange, "设置锁定范围：1-360 或 full。");
    RegConsoleCmd("sm_botmode", Command_SetMode, "设置触发方式：always、fire 或 right。");
    RegConsoleCmd("sm_botsmooth", Command_SetSmooth, "设置 1-30 的平滑度。");
    RegConsoleCmd("sm_botradar", Command_ToggleRadar, "切换雷达透视。");
    RegConsoleCmd("sm_botradar_on", Command_EnableRadar, "开启雷达透视。");
    RegConsoleCmd("sm_botradar_off", Command_DisableRadar, "关闭雷达透视。");
    RegConsoleCmd("sm_bottrigger", Command_ToggleTrigger, "切换自动扳机。");
    RegConsoleCmd("sm_bottrigger_on", Command_EnableTrigger, "开启自动扳机。");
    RegConsoleCmd("sm_bottrigger_off", Command_DisableTrigger, "关闭自动扳机。");
    RegConsoleCmd("sm_botpreset", Command_Preset, "应用或保存预设：practice、fun、save、custom。");
    RegConsoleCmd("sm_suotou", Command_ToggleHeadlock, "切换单机 Bot 锁头开关。");
    RegConsoleCmd("sm_suotou_menu", Command_OpenMenu, "打开中文锁头设置菜单。");
    HookEvent("player_spawn", Event_PlayerSpawn, EventHookMode_Post);

    g_CustomPresetCookie = new Cookie(
        "bot_headlock_custom_preset",
        "单机 Bot 锁头自定义预设",
        CookieAccess_Private
    );

    AutoExecConfig(true, "bot_headlock");
    CreateTimer(0.20, Timer_RadarReveal, _, TIMER_REPEAT);
    LogMessage("Offline Bot Headlock v1.6.0 loaded.");

    for (int client = 1; client <= MaxClients; client++)
    {
        if (IsClientInGame(client) && !IsFakeClient(client))
        {
            g_HeadlockEnabled[client] = g_CvarAutoEnable.BoolValue;
            ResetAimState(client);
            ResetTriggerState(client);
        }
    }
}

public void OnClientPutInServer(int client)
{
    if (!IsFakeClient(client))
    {
        g_HeadlockEnabled[client] = g_CvarAutoEnable.BoolValue;
        g_HasAnnounced[client] = false;
        g_GuardWarned[client] = false;
        g_ManualChoice[client] = false;
        g_ManualAimUntil[client] = 0.0;
        g_TargetSequence[client] = 0;
        ResetAimState(client);
        ResetTriggerState(client);
    }
}

public void OnClientDisconnect(int client)
{
    g_HeadlockEnabled[client] = false;
    g_HasAnnounced[client] = false;
    g_GuardWarned[client] = false;
    g_ManualChoice[client] = false;
    g_ManualAimUntil[client] = 0.0;
    g_TargetSequence[client] = 0;
    ResetAimState(client);
    ResetTriggerState(client);
}

public void Event_PlayerSpawn(Event event, const char[] name, bool dontBroadcast)
{
    int client = GetClientOfUserId(event.GetInt("userid"));
    if (client <= 0 || !IsClientInGame(client) || IsFakeClient(client))
    {
        return;
    }

    if (g_CvarAutoEnable.BoolValue && !g_ManualChoice[client])
    {
        g_HeadlockEnabled[client] = true;
        g_GuardWarned[client] = false;
        g_ManualAimUntil[client] = 0.0;
        ResetAimState(client);
        ResetTriggerState(client);
    }

    if (!g_HasAnnounced[client])
    {
        g_HasAnnounced[client] = true;
        PrintToChat(client, "\x04[锁头 1.6.0]\x01 已就绪，功能默认关闭；输入 !botmenu 打开设置。");
        PrintHintText(client, "锁头 1.6.0 已就绪（默认关闭）\n输入 !botmenu 打开设置");
        LogMessage("Initialized human client %N. Headlock enabled: %d.", client, g_HeadlockEnabled[client] ? 1 : 0);
    }
}

public Action Command_ToggleHeadlock(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (!IsOfflineBotSession(client, true))
    {
        g_HeadlockEnabled[client] = false;
        return Plugin_Handled;
    }

    g_HeadlockEnabled[client] = !g_HeadlockEnabled[client];
    g_ManualChoice[client] = true;
    g_GuardWarned[client] = false;
    ResetAimState(client);
    char modeName[64];
    GetActivationName(modeName, sizeof(modeName));
    PrintToChat(client, "\x04[锁头]\x01 锁头已%s；当前触发：%s。", g_HeadlockEnabled[client] ? "开启" : "关闭", modeName);
    return Plugin_Handled;
}

public Action Command_EnableHeadlock(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (!IsOfflineBotSession(client, true))
    {
        g_HeadlockEnabled[client] = false;
        return Plugin_Handled;
    }

    g_HeadlockEnabled[client] = true;
    g_ManualChoice[client] = true;
    g_GuardWarned[client] = false;
    ResetAimState(client);
    char modeName[64];
    GetActivationName(modeName, sizeof(modeName));
    PrintToChat(client, "\x04[锁头]\x01 锁头已开启；当前触发：%s。", modeName);
    return Plugin_Handled;
}

public Action Command_DisableHeadlock(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    g_HeadlockEnabled[client] = false;
    g_ManualChoice[client] = true;
    ResetAimState(client);
    PrintToChat(client, "\x04[锁头]\x01 锁头已关闭。");
    return Plugin_Handled;
}

public Action Command_HeadlockStatus(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    PrintBotStatus(client);
    return Plugin_Handled;
}

public Action Command_OpenMenu(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    ShowBotLockMenu(client);
    return Plugin_Handled;
}

public Action Command_SetRange(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (args < 1)
    {
        PrintToChat(client, "\x04[锁头]\x01 用法：!botrange <1-360|full>");
        return Plugin_Handled;
    }

    char value[32];
    GetCmdArg(1, value, sizeof(value));

    float fov = StrEqual(value, "full", false) ? 360.0 : StringToFloat(value);
    if (fov < 1.0 || fov > 360.0)
    {
        PrintToChat(client, "\x04[锁头]\x01 范围必须是 1-360 或 full。");
        return Plugin_Handled;
    }

    g_CvarFov.FloatValue = fov;
    ResetAimState(client);
    PrintToChat(client, "\x04[锁头]\x01 锁定范围已设为 %.0f 度。", fov);
    return Plugin_Handled;
}

public Action Command_SetMode(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (args < 1)
    {
        PrintToChat(client, "\x04[锁头]\x01 用法：!botmode <always|fire|right>");
        return Plugin_Handled;
    }

    char value[32];
    GetCmdArg(1, value, sizeof(value));

    if (StrEqual(value, "always", false))
    {
        g_CvarActivation.IntValue = 0;
    }
    else if (StrEqual(value, "fire", false))
    {
        g_CvarActivation.IntValue = 1;
    }
    else if (StrEqual(value, "right", false) || StrEqual(value, "rightclick", false))
    {
        g_CvarActivation.IntValue = 2;
    }
    else
    {
        PrintToChat(client, "\x04[锁头]\x01 模式必须是 always、fire 或 right。");
        return Plugin_Handled;
    }

    char modeName[64];
    ResetAimState(client);
    GetActivationName(modeName, sizeof(modeName));
    PrintToChat(client, "\x04[锁头]\x01 触发方式已设为：%s。", modeName);
    return Plugin_Handled;
}

public Action Command_SetSmooth(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (args < 1)
    {
        PrintToChat(client, "\x04[锁头]\x01 用法：!botsmooth <1-30>");
        return Plugin_Handled;
    }

    char value[32];
    GetCmdArg(1, value, sizeof(value));
    float smooth = StringToFloat(value);

    if (smooth < 1.0 || smooth > 30.0)
    {
        PrintToChat(client, "\x04[锁头]\x01 平滑度必须在 1 到 30 之间。");
        return Plugin_Handled;
    }

    g_CvarSmooth.FloatValue = smooth;
    PrintToChat(client, "\x04[锁头]\x01 平滑度已设为 %.1f。", smooth);
    return Plugin_Handled;
}

public Action Command_ToggleRadar(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (!g_CvarRadarReveal.BoolValue && !IsOfflineBotSession(client, true))
    {
        return Plugin_Handled;
    }

    g_CvarRadarReveal.BoolValue = !g_CvarRadarReveal.BoolValue;
    if (!g_CvarRadarReveal.BoolValue)
    {
        ClearBotRadarSpots();
    }

    PrintToChat(client, "\x04[雷达透视]\x01 已%s。", g_CvarRadarReveal.BoolValue ? "开启" : "关闭");
    return Plugin_Handled;
}

public Action Command_EnableRadar(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (!IsOfflineBotSession(client, true))
    {
        return Plugin_Handled;
    }

    g_CvarRadarReveal.BoolValue = true;
    PrintToChat(client, "\x04[雷达透视]\x01 已开启。");
    return Plugin_Handled;
}

public Action Command_DisableRadar(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[锁头] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    g_CvarRadarReveal.BoolValue = false;
    ClearBotRadarSpots();
    PrintToChat(client, "\x04[雷达透视]\x01 已关闭。");
    return Plugin_Handled;
}

public Action Command_ToggleTrigger(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[自动扳机] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (!g_CvarTriggerEnable.BoolValue && !IsOfflineBotSession(client, true))
    {
        return Plugin_Handled;
    }

    g_CvarTriggerEnable.BoolValue = !g_CvarTriggerEnable.BoolValue;
    ResetTriggerState(client);
    PrintToChat(client, "\x04[自动扳机]\x01 已%s。", g_CvarTriggerEnable.BoolValue ? "开启" : "关闭");
    return Plugin_Handled;
}

public Action Command_EnableTrigger(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[自动扳机] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (!IsOfflineBotSession(client, true))
    {
        return Plugin_Handled;
    }

    g_CvarTriggerEnable.BoolValue = true;
    ResetTriggerState(client);
    PrintToChat(client, "\x04[自动扳机]\x01 已开启。");
    return Plugin_Handled;
}

public Action Command_DisableTrigger(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[自动扳机] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    g_CvarTriggerEnable.BoolValue = false;
    ResetTriggerState(client);
    PrintToChat(client, "\x04[自动扳机]\x01 已关闭。");
    return Plugin_Handled;
}

public Action Command_Preset(int client, int args)
{
    if (!IsUsablePlayer(client))
    {
        ReplyToCommand(client, "[预设] 此指令只能在游戏内使用。");
        return Plugin_Handled;
    }

    if (args < 1)
    {
        ShowPresetMenu(client);
        return Plugin_Handled;
    }

    char value[32];
    GetCmdArg(1, value, sizeof(value));

    if (StrEqual(value, "practice", false))
    {
        ApplyPracticePreset(client);
    }
    else if (StrEqual(value, "fun", false))
    {
        ApplyFunPreset(client);
    }
    else if (StrEqual(value, "save", false))
    {
        SaveCustomPreset(client);
    }
    else if (StrEqual(value, "custom", false) || StrEqual(value, "load", false))
    {
        LoadCustomPreset(client);
    }
    else
    {
        PrintToChat(client, "\x04[预设]\x01 用法：!botpreset <practice|fun|save|custom>");
    }

    return Plugin_Handled;
}

void ShowBotLockMenu(int client)
{
    char rangeName[32];
    char modeName[64];
    char hitboxName[32];
    char selectionName[32];
    GetRangeName(rangeName, sizeof(rangeName));
    GetActivationName(modeName, sizeof(modeName));
    GetHitboxName(hitboxName, sizeof(hitboxName));
    GetTargetSelectionName(selectionName, sizeof(selectionName));

    char title[256];
    Format(
        title,
        sizeof(title),
        "锁头 1.6.0 设置\n状态：%s | 范围：%s\n部位：%s | 目标：%s\n触发：%s | 扳机：%s",
        g_HeadlockEnabled[client] ? "开启" : "关闭",
        rangeName,
        hitboxName,
        selectionName,
        modeName,
        g_CvarTriggerEnable.BoolValue ? "开启" : "关闭"
    );

    Menu menu = new Menu(MenuHandler_BotLock);
    menu.SetTitle(title);

    char item[96];
    Format(item, sizeof(item), "%s锁头", g_HeadlockEnabled[client] ? "关闭" : "开启");
    menu.AddItem("toggle", item);

    menu.AddItem("preset", "配置预设");

    Format(item, sizeof(item), "锁定范围：%s", rangeName);
    menu.AddItem("range", item);

    Format(item, sizeof(item), "触发方式：%s", modeName);
    menu.AddItem("activation", item);

    Format(item, sizeof(item), "平滑度：%.1f", g_CvarSmooth.FloatValue);
    menu.AddItem("smooth", item);

    Format(item, sizeof(item), "击打部位：%s", hitboxName);
    menu.AddItem("hitbox", item);

    Format(item, sizeof(item), "目标选择：%s", selectionName);
    menu.AddItem("selection", item);

    Format(item, sizeof(item), "目标切换延迟：%.2f 秒", g_CvarTargetSwitchDelay.FloatValue);
    menu.AddItem("switchdelay", item);

    Format(item, sizeof(item), "允许隔墙锁定：%s", g_CvarVisibleOnly.BoolValue ? "关闭" : "开启");
    menu.AddItem("visible", item);

    Format(item, sizeof(item), "雷达透视：%s", g_CvarRadarReveal.BoolValue ? "开启" : "关闭");
    menu.AddItem("radar", item);

    Format(item, sizeof(item), "自动扳机设置：%s", g_CvarTriggerEnable.BoolValue ? "开启" : "关闭");
    menu.AddItem("trigger", item);

    Format(item, sizeof(item), "后坐力补偿：%s", g_CvarRecoilCompensation.BoolValue ? "开启" : "关闭");
    menu.AddItem("recoil", item);

    menu.AddItem("status", "在聊天框显示当前状态");
    menu.ExitButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_BotLock(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[32];
        menu.GetItem(item, info, sizeof(info));

        if (StrEqual(info, "toggle"))
        {
            if (g_HeadlockEnabled[client])
            {
                g_HeadlockEnabled[client] = false;
                g_ManualChoice[client] = true;
                ResetAimState(client);
                PrintToChat(client, "\x04[锁头]\x01 锁头已关闭。");
            }
            else if (IsOfflineBotSession(client, true))
            {
                g_HeadlockEnabled[client] = true;
                g_ManualChoice[client] = true;
                g_GuardWarned[client] = false;
                ResetAimState(client);
                char currentMode[64];
                GetActivationName(currentMode, sizeof(currentMode));
                PrintToChat(client, "\x04[锁头]\x01 锁头已开启；当前触发：%s。", currentMode);
            }
        }
        else if (StrEqual(info, "preset"))
        {
            ShowPresetMenu(client);
            return 0;
        }
        else if (StrEqual(info, "range"))
        {
            ShowRangeMenu(client);
            return 0;
        }
        else if (StrEqual(info, "activation"))
        {
            ShowActivationMenu(client);
            return 0;
        }
        else if (StrEqual(info, "smooth"))
        {
            ShowSmoothMenu(client);
            return 0;
        }
        else if (StrEqual(info, "hitbox"))
        {
            ShowHitboxMenu(client);
            return 0;
        }
        else if (StrEqual(info, "selection"))
        {
            ShowTargetSelectionMenu(client);
            return 0;
        }
        else if (StrEqual(info, "switchdelay"))
        {
            ShowSwitchDelayMenu(client);
            return 0;
        }
        else if (StrEqual(info, "visible"))
        {
            g_CvarVisibleOnly.BoolValue = !g_CvarVisibleOnly.BoolValue;
            ResetAimState(client);
        }
        else if (StrEqual(info, "radar"))
        {
            g_CvarRadarReveal.BoolValue = !g_CvarRadarReveal.BoolValue;
            if (!g_CvarRadarReveal.BoolValue)
            {
                ClearBotRadarSpots();
            }
        }
        else if (StrEqual(info, "trigger"))
        {
            ShowTriggerSettingsMenu(client);
            return 0;
        }
        else if (StrEqual(info, "recoil"))
        {
            g_CvarRecoilCompensation.BoolValue = !g_CvarRecoilCompensation.BoolValue;
        }
        else if (StrEqual(info, "status"))
        {
            PrintBotStatus(client);
        }

        ShowBotLockMenu(client);
    }

    return 0;
}

void ShowRangeMenu(int client)
{
    Menu menu = new Menu(MenuHandler_Range);
    menu.SetTitle("锁头范围");
    menu.AddItem("15", "小范围 - 15 度");
    menu.AddItem("45", "中等范围 - 45 度");
    menu.AddItem("90", "大范围 - 90 度");
    menu.AddItem("180", "超大范围 - 180 度");
    menu.AddItem("360", "全范围 - 360 度");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_Range(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarFov.FloatValue = StringToFloat(info);
        ResetAimState(client);
        ShowBotLockMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowBotLockMenu(client);
    }

    return 0;
}

void ShowActivationMenu(int client)
{
    Menu menu = new Menu(MenuHandler_Activation);
    menu.SetTitle("锁头触发方式");
    menu.AddItem("1", "按住鼠标左键时锁定");
    menu.AddItem("2", "按住鼠标右键时锁定");
    menu.AddItem("0", "自动辅助（移动鼠标可挣脱）");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_Activation(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarActivation.IntValue = StringToInt(info);
        ResetAimState(client);
        ShowBotLockMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowBotLockMenu(client);
    }

    return 0;
}

void ShowSmoothMenu(int client)
{
    Menu menu = new Menu(MenuHandler_Smooth);
    menu.SetTitle("锁头平滑度");
    menu.AddItem("1", "瞬间锁定 - 1");
    menu.AddItem("3", "快速跟随 - 3");
    menu.AddItem("6", "平滑跟随 - 6");
    menu.AddItem("10", "缓慢跟随 - 10");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_Smooth(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarSmooth.FloatValue = StringToFloat(info);
        ShowBotLockMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowBotLockMenu(client);
    }

    return 0;
}

void ShowPresetMenu(int client)
{
    Menu menu = new Menu(MenuHandler_Preset);
    menu.SetTitle("配置预设");
    menu.AddItem("practice", "精准练习：45度、平滑6、左键锁头");
    menu.AddItem("fun", "娱乐模式：全范围、随机目标、雷达和扳机");
    menu.AddItem("save", "保存当前设置为自定义预设");
    menu.AddItem("custom", "载入自定义预设");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_Preset(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[32];
        menu.GetItem(item, info, sizeof(info));

        if (StrEqual(info, "practice"))
        {
            ApplyPracticePreset(client);
        }
        else if (StrEqual(info, "fun"))
        {
            ApplyFunPreset(client);
        }
        else if (StrEqual(info, "save"))
        {
            SaveCustomPreset(client);
        }
        else if (StrEqual(info, "custom"))
        {
            LoadCustomPreset(client);
        }

        ShowBotLockMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowBotLockMenu(client);
    }

    return 0;
}

void ApplyPracticePreset(int client)
{
    if (!IsOfflineBotSession(client, true))
    {
        return;
    }

    g_HeadlockEnabled[client] = true;
    g_ManualChoice[client] = true;
    g_CvarFov.FloatValue = 45.0;
    g_CvarSmooth.FloatValue = 6.0;
    g_CvarActivation.IntValue = 1;
    g_CvarVisibleOnly.BoolValue = true;
    g_CvarRecoilCompensation.BoolValue = false;
    g_CvarRadarReveal.BoolValue = false;
    g_CvarTriggerEnable.BoolValue = false;
    g_CvarTriggerDelay.FloatValue = 0.08;
    g_CvarTriggerMode.IntValue = 0;
    g_CvarTriggerWeaponFilter.IntValue = 0;
    g_CvarTargetSwitchDelay.FloatValue = 0.15;
    g_CvarAimHitbox.IntValue = 0;
    g_CvarTargetSelection.IntValue = 0;
    ClearBotRadarSpots();
    ResetAimState(client);
    ResetTriggerState(client);
    PrintToChat(client, "\x04[预设]\x01 已应用精准练习预设；按住鼠标左键时锁头。");
}

void ApplyFunPreset(int client)
{
    if (!IsOfflineBotSession(client, true))
    {
        return;
    }

    g_HeadlockEnabled[client] = true;
    g_ManualChoice[client] = true;
    g_CvarFov.FloatValue = 360.0;
    g_CvarSmooth.FloatValue = 1.0;
    g_CvarActivation.IntValue = 0;
    g_CvarVisibleOnly.BoolValue = true;
    g_CvarRecoilCompensation.BoolValue = true;
    g_CvarRadarReveal.BoolValue = true;
    g_CvarTriggerEnable.BoolValue = true;
    g_CvarTriggerDelay.FloatValue = 0.03;
    g_CvarTriggerMode.IntValue = 1;
    g_CvarTriggerWeaponFilter.IntValue = 0;
    g_CvarTargetSwitchDelay.FloatValue = 0.05;
    g_CvarAimHitbox.IntValue = 2;
    g_CvarTargetSelection.IntValue = 2;
    ResetAimState(client);
    ResetTriggerState(client);
    PrintToChat(client, "\x04[预设]\x01 已应用娱乐模式；移动鼠标仍可暂时挣脱锁定。");
}

void SaveCustomPreset(int client)
{
    if (!AreClientCookiesCached(client))
    {
        PrintToChat(client, "\x04[预设]\x01 设置存储尚未就绪，请稍后再试。");
        return;
    }

    char data[256];
    Format(
        data,
        sizeof(data),
        "%d|%.2f|%.2f|%d|%d|%d|%d|%d|%.2f|%d|%d|%.2f|%d|%d",
        g_HeadlockEnabled[client] ? 1 : 0,
        g_CvarFov.FloatValue,
        g_CvarSmooth.FloatValue,
        g_CvarActivation.IntValue,
        g_CvarVisibleOnly.IntValue,
        g_CvarRecoilCompensation.IntValue,
        g_CvarRadarReveal.IntValue,
        g_CvarTriggerEnable.IntValue,
        g_CvarTriggerDelay.FloatValue,
        g_CvarTriggerMode.IntValue,
        g_CvarTriggerWeaponFilter.IntValue,
        g_CvarTargetSwitchDelay.FloatValue,
        g_CvarAimHitbox.IntValue,
        g_CvarTargetSelection.IntValue
    );
    g_CustomPresetCookie.Set(client, data);
    PrintToChat(client, "\x04[预设]\x01 当前设置已保存为自定义预设。");
}

void LoadCustomPreset(int client)
{
    if (!AreClientCookiesCached(client))
    {
        PrintToChat(client, "\x04[预设]\x01 设置存储尚未就绪，请稍后再试。");
        return;
    }

    char data[256];
    g_CustomPresetCookie.Get(client, data, sizeof(data));
    if (data[0] == '\0')
    {
        PrintToChat(client, "\x04[预设]\x01 还没有保存过自定义预设。");
        return;
    }

    char fields[14][32];
    if (ExplodeString(data, "|", fields, sizeof(fields), sizeof(fields[])) != 14)
    {
        PrintToChat(client, "\x04[预设]\x01 自定义预设格式无效，请重新保存。");
        return;
    }

    bool wantsActiveFeature = StringToInt(fields[0]) != 0
        || StringToInt(fields[6]) != 0
        || StringToInt(fields[7]) != 0;
    if (wantsActiveFeature && !IsOfflineBotSession(client, true))
    {
        return;
    }

    g_HeadlockEnabled[client] = StringToInt(fields[0]) != 0;
    g_ManualChoice[client] = true;
    g_CvarFov.FloatValue = StringToFloat(fields[1]);
    g_CvarSmooth.FloatValue = StringToFloat(fields[2]);
    g_CvarActivation.IntValue = StringToInt(fields[3]);
    g_CvarVisibleOnly.BoolValue = StringToInt(fields[4]) != 0;
    g_CvarRecoilCompensation.BoolValue = StringToInt(fields[5]) != 0;
    g_CvarRadarReveal.BoolValue = StringToInt(fields[6]) != 0;
    g_CvarTriggerEnable.BoolValue = StringToInt(fields[7]) != 0;
    g_CvarTriggerDelay.FloatValue = StringToFloat(fields[8]);
    g_CvarTriggerMode.IntValue = StringToInt(fields[9]);
    g_CvarTriggerWeaponFilter.IntValue = StringToInt(fields[10]);
    g_CvarTargetSwitchDelay.FloatValue = StringToFloat(fields[11]);
    g_CvarAimHitbox.IntValue = StringToInt(fields[12]);
    g_CvarTargetSelection.IntValue = StringToInt(fields[13]);

    if (!g_CvarRadarReveal.BoolValue)
    {
        ClearBotRadarSpots();
    }
    ResetAimState(client);
    ResetTriggerState(client);
    PrintToChat(client, "\x04[预设]\x01 已载入自定义预设。");
}

void ShowHitboxMenu(int client)
{
    Menu menu = new Menu(MenuHandler_Hitbox);
    menu.SetTitle("击打部位");
    menu.AddItem("0", "头部");
    menu.AddItem("1", "胸部");
    menu.AddItem("2", "随机（每次切换目标决定）");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_Hitbox(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarAimHitbox.IntValue = StringToInt(info);
        ResetAimState(client);
        ShowBotLockMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowBotLockMenu(client);
    }
    return 0;
}

void ShowTargetSelectionMenu(int client)
{
    Menu menu = new Menu(MenuHandler_TargetSelection);
    menu.SetTitle("目标选择规则");
    menu.AddItem("0", "准星最近");
    menu.AddItem("1", "距离最近");
    menu.AddItem("2", "范围内随机 Bot");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_TargetSelection(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarTargetSelection.IntValue = StringToInt(info);
        ResetAimState(client);
        ShowBotLockMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowBotLockMenu(client);
    }
    return 0;
}

void ShowSwitchDelayMenu(int client)
{
    Menu menu = new Menu(MenuHandler_SwitchDelay);
    menu.SetTitle("目标切换延迟");
    menu.AddItem("0.00", "无延迟");
    menu.AddItem("0.05", "极短 - 0.05 秒");
    menu.AddItem("0.15", "默认 - 0.15 秒");
    menu.AddItem("0.30", "明显停顿 - 0.30 秒");
    menu.AddItem("0.60", "慢速切换 - 0.60 秒");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_SwitchDelay(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarTargetSwitchDelay.FloatValue = StringToFloat(info);
        ResetAimState(client);
        ShowBotLockMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowBotLockMenu(client);
    }
    return 0;
}

void ShowTriggerSettingsMenu(int client)
{
    char modeName[32];
    char weaponName[32];
    GetTriggerModeName(modeName, sizeof(modeName));
    GetTriggerWeaponName(weaponName, sizeof(weaponName));

    char title[192];
    Format(title, sizeof(title), "自动扳机设置\n状态：%s | 延迟：%.2f 秒\n模式：%s | 武器：%s", g_CvarTriggerEnable.BoolValue ? "开启" : "关闭", g_CvarTriggerDelay.FloatValue, modeName, weaponName);

    Menu menu = new Menu(MenuHandler_TriggerSettings);
    menu.SetTitle(title);
    menu.AddItem("toggle", g_CvarTriggerEnable.BoolValue ? "关闭自动扳机" : "开启自动扳机");
    menu.AddItem("delay", "设置反应延迟");
    menu.AddItem("mode", "设置单发/连续模式");
    menu.AddItem("weapons", "设置武器范围");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_TriggerSettings(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[32];
        menu.GetItem(item, info, sizeof(info));

        if (StrEqual(info, "toggle"))
        {
            if (g_CvarTriggerEnable.BoolValue)
            {
                g_CvarTriggerEnable.BoolValue = false;
                ResetTriggerState(client);
            }
            else if (IsOfflineBotSession(client, true))
            {
                g_CvarTriggerEnable.BoolValue = true;
                ResetTriggerState(client);
            }
            ShowTriggerSettingsMenu(client);
        }
        else if (StrEqual(info, "delay"))
        {
            ShowTriggerDelayMenu(client);
        }
        else if (StrEqual(info, "mode"))
        {
            ShowTriggerModeMenu(client);
        }
        else if (StrEqual(info, "weapons"))
        {
            ShowTriggerWeaponMenu(client);
        }
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowBotLockMenu(client);
    }
    return 0;
}

void ShowTriggerDelayMenu(int client)
{
    Menu menu = new Menu(MenuHandler_TriggerDelay);
    menu.SetTitle("自动扳机反应延迟");
    menu.AddItem("0.00", "立即开火 - 0.00 秒");
    menu.AddItem("0.03", "极快 - 0.03 秒");
    menu.AddItem("0.08", "默认 - 0.08 秒");
    menu.AddItem("0.15", "自然 - 0.15 秒");
    menu.AddItem("0.25", "慢速 - 0.25 秒");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_TriggerDelay(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarTriggerDelay.FloatValue = StringToFloat(info);
        ResetTriggerState(client);
        ShowTriggerSettingsMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowTriggerSettingsMenu(client);
    }
    return 0;
}

void ShowTriggerModeMenu(int client)
{
    Menu menu = new Menu(MenuHandler_TriggerMode);
    menu.SetTitle("自动扳机开火模式");
    menu.AddItem("0", "单发：每次对准目标只开一枪");
    menu.AddItem("1", "连续：目标保持在准星下持续开火");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_TriggerMode(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarTriggerMode.IntValue = StringToInt(info);
        ResetTriggerState(client);
        ShowTriggerSettingsMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowTriggerSettingsMenu(client);
    }
    return 0;
}

void ShowTriggerWeaponMenu(int client)
{
    Menu menu = new Menu(MenuHandler_TriggerWeapon);
    menu.SetTitle("自动扳机武器范围");
    menu.AddItem("0", "全部枪械");
    menu.AddItem("1", "仅手枪");
    menu.AddItem("2", "仅狙击枪");
    menu.AddItem("3", "仅主武器");
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MenuHandler_TriggerWeapon(Menu menu, MenuAction action, int client, int item)
{
    if (action == MenuAction_End)
    {
        delete menu;
    }
    else if (action == MenuAction_Select && IsUsablePlayer(client))
    {
        char info[16];
        menu.GetItem(item, info, sizeof(info));
        g_CvarTriggerWeaponFilter.IntValue = StringToInt(info);
        ResetTriggerState(client);
        ShowTriggerSettingsMenu(client);
    }
    else if (action == MenuAction_Cancel && item == MenuCancel_ExitBack && IsUsablePlayer(client))
    {
        ShowTriggerSettingsMenu(client);
    }
    return 0;
}

void PrintBotStatus(int client)
{
    char rangeName[32];
    char modeName[64];
    char hitboxName[32];
    char selectionName[32];
    char triggerModeName[32];
    char triggerWeaponName[32];
    GetRangeName(rangeName, sizeof(rangeName));
    GetActivationName(modeName, sizeof(modeName));
    GetHitboxName(hitboxName, sizeof(hitboxName));
    GetTargetSelectionName(selectionName, sizeof(selectionName));
    GetTriggerModeName(triggerModeName, sizeof(triggerModeName));
    GetTriggerWeaponName(triggerWeaponName, sizeof(triggerWeaponName));

    PrintToChat(
        client,
        "\x04[锁头]\x01 %s | 范围：%s | 部位：%s | 目标：%s | 雷达：%s | 扳机：%s",
        g_HeadlockEnabled[client] ? "开启" : "关闭",
        rangeName,
        hitboxName,
        selectionName,
        g_CvarRadarReveal.BoolValue ? "开启" : "关闭",
        g_CvarTriggerEnable.BoolValue ? "开启" : "关闭"
    );
    PrintToConsole(client, "[锁头] 触发：%s | 平滑：%.1f | 切换延迟：%.2f | 允许隔墙：%d | 后坐力：%d", modeName, g_CvarSmooth.FloatValue, g_CvarTargetSwitchDelay.FloatValue, g_CvarVisibleOnly.BoolValue ? 0 : 1, g_CvarRecoilCompensation.IntValue);
    PrintToConsole(client, "[自动扳机] 模式：%s | 武器：%s | 反应延迟：%.2f 秒", triggerModeName, triggerWeaponName, g_CvarTriggerDelay.FloatValue);
}

void GetRangeName(char[] buffer, int maxLength)
{
    if (g_CvarFov.FloatValue >= 359.5)
    {
        strcopy(buffer, maxLength, "全范围 360 度");
    }
    else
    {
        Format(buffer, maxLength, "%.0f 度", g_CvarFov.FloatValue);
    }
}

void GetActivationName(char[] buffer, int maxLength)
{
    switch (g_CvarActivation.IntValue)
    {
        case 0: strcopy(buffer, maxLength, "自动辅助");
        case 1: strcopy(buffer, maxLength, "鼠标左键");
        case 2: strcopy(buffer, maxLength, "鼠标右键");
    }
}

void GetHitboxName(char[] buffer, int maxLength)
{
    switch (g_CvarAimHitbox.IntValue)
    {
        case 0: strcopy(buffer, maxLength, "头部");
        case 1: strcopy(buffer, maxLength, "胸部");
        case 2: strcopy(buffer, maxLength, "随机");
    }
}

void GetTargetSelectionName(char[] buffer, int maxLength)
{
    switch (g_CvarTargetSelection.IntValue)
    {
        case 0: strcopy(buffer, maxLength, "准星最近");
        case 1: strcopy(buffer, maxLength, "距离最近");
        case 2: strcopy(buffer, maxLength, "随机");
    }
}

void GetTriggerModeName(char[] buffer, int maxLength)
{
    strcopy(buffer, maxLength, g_CvarTriggerMode.IntValue == 0 ? "单发" : "连续");
}

void GetTriggerWeaponName(char[] buffer, int maxLength)
{
    switch (g_CvarTriggerWeaponFilter.IntValue)
    {
        case 0: strcopy(buffer, maxLength, "全部枪械");
        case 1: strcopy(buffer, maxLength, "仅手枪");
        case 2: strcopy(buffer, maxLength, "仅狙击枪");
        case 3: strcopy(buffer, maxLength, "仅主武器");
    }
}

bool IsUsablePlayer(int client)
{
    return client > 0
        && client <= MaxClients
        && IsClientInGame(client)
        && !IsFakeClient(client);
}

public Action Timer_RadarReveal(Handle timer)
{
    if (!g_CvarRadarReveal.BoolValue)
    {
        return Plugin_Continue;
    }

    for (int client = 1; client <= MaxClients; client++)
    {
        if (!IsUsablePlayer(client) || !IsOfflineBotSession(client, false))
        {
            continue;
        }

        int clientTeam = GetClientTeam(client);
        if (clientTeam < 2)
        {
            continue;
        }

        bool teammatesAreEnemies = g_CvarTeammatesAreEnemies != null
            && g_CvarTeammatesAreEnemies.BoolValue;

        for (int target = 1; target <= MaxClients; target++)
        {
            if (!IsClientInGame(target)
                || !IsPlayerAlive(target)
                || !IsFakeClient(target)
                || GetClientTeam(target) < 2
                || (GetClientTeam(target) == clientTeam && !teammatesAreEnemies)
                || !HasEntProp(target, Prop_Send, "m_bSpotted"))
            {
                continue;
            }

            SetEntProp(target, Prop_Send, "m_bSpotted", 1);
        }
    }

    return Plugin_Continue;
}

void ClearBotRadarSpots()
{
    for (int target = 1; target <= MaxClients; target++)
    {
        if (IsClientInGame(target)
            && IsFakeClient(target)
            && HasEntProp(target, Prop_Send, "m_bSpotted"))
        {
            SetEntProp(target, Prop_Send, "m_bSpotted", 0);
        }
    }
}

public Action OnPlayerRunCmd(
    int client,
    int &buttons,
    int &impulse,
    float velocity[3],
    float angles[3],
    int &weapon,
    int &subtype,
    int &cmdnum,
    int &tickcount,
    int &seed,
    int mouse[2]
)
{
    // This forward also runs for every Bot. Never let a global setting make a
    // fake client enter the human-only aim or trigger path.
    if (!IsUsablePlayer(client))
    {
        return Plugin_Continue;
    }

    if (!g_CvarEnable.BoolValue
        || (!g_HeadlockEnabled[client] && !g_CvarTriggerEnable.BoolValue))
    {
        return Plugin_Continue;
    }

    // Deathmatch calls this forward while the player is dead or waiting to
    // respawn. Pause during that state, but do not turn the feature off.
    if (!IsPlayerAlive(client))
    {
        ResetAimState(client);
        ResetTriggerState(client);
        return Plugin_Continue;
    }

    if (!IsOfflineBotSession(client, !g_GuardWarned[client]))
    {
        g_GuardWarned[client] = true;
        g_HeadlockEnabled[client] = false;
        g_CvarTriggerEnable.BoolValue = false;
        ResetAimState(client);
        ResetTriggerState(client);
        return Plugin_Continue;
    }

    bool changed = false;

    if (!g_HeadlockEnabled[client] && g_AimTarget[client] != -1)
    {
        ResetAimState(client);
    }

    if (g_HeadlockEnabled[client])
    {
        int activation = g_CvarActivation.IntValue;
        bool shouldAim = true;

        // In always-follow mode, let real mouse input temporarily take control.
        // The short cooldown prevents the aim from snapping back the instant the
        // player stops moving the mouse.
        if (activation == 0)
        {
            if (mouse[0] != 0 || mouse[1] != 0)
            {
                g_ManualAimUntil[client] = GetGameTime() + g_CvarManualOverrideTime.FloatValue;
                shouldAim = false;
            }
            else if (GetGameTime() < g_ManualAimUntil[client])
            {
                shouldAim = false;
            }
        }
        else
        {
            g_ManualAimUntil[client] = 0.0;
        }

        if ((activation == 1 && (buttons & IN_ATTACK) == 0)
            || (activation == 2 && (buttons & IN_ATTACK2) == 0))
        {
            shouldAim = false;
        }

        if (shouldAim)
        {
            float targetAngles[3];
            int target = FindBestBotTarget(client, angles, targetAngles);
            if (target != -1)
            {
                ApplyRecoilCompensation(client, targetAngles);

                float smooth = g_CvarSmooth.FloatValue;
                angles[0] = NormalizeAngle(angles[0] + AngleDifference(targetAngles[0], angles[0]) / smooth);
                angles[1] = NormalizeAngle(angles[1] + AngleDifference(targetAngles[1], angles[1]) / smooth);
                angles[2] = 0.0;

                // CS:GO does not reliably rotate a human client's visible view when only
                // the command-angle copyback buffer is changed. Apply the calculated eye
                // angles explicitly on the server as well.
                TeleportEntity(client, NULL_VECTOR, angles, NULL_VECTOR);
                changed = true;
            }
        }
    }

    if (g_CvarTriggerEnable.BoolValue && ApplyAutoTrigger(client, buttons, angles))
    {
        changed = true;
    }

    return changed ? Plugin_Changed : Plugin_Continue;
}

bool ApplyAutoTrigger(int client, int &buttons, const float viewAngles[3])
{
    // Never interfere with the player's own left-button input.
    if ((buttons & IN_ATTACK) != 0)
    {
        g_TriggerReleasePending[client] = false;
        return false;
    }

    if (!IsTriggerWeaponReady(client))
    {
        ResetTriggerState(client);
        return false;
    }

    // Send a release frame after every generated press. This also allows
    // semi-automatic weapons to fire repeatedly while the target stays under
    // the crosshair.
    if (g_TriggerReleasePending[client])
    {
        g_TriggerReleasePending[client] = false;
        return false;
    }

    int target = GetBotUnderCrosshair(client, viewAngles);
    if (target == -1)
    {
        ResetTriggerState(client);
        return false;
    }

    float now = GetGameTime();
    if (target != g_TriggerTarget[client])
    {
        g_TriggerTarget[client] = target;
        g_TriggerReadyAt[client] = now + g_CvarTriggerDelay.FloatValue;
        g_TriggerHasFired[client] = false;
    }

    if (now < g_TriggerReadyAt[client])
    {
        return false;
    }

    if (g_CvarTriggerMode.IntValue == 0 && g_TriggerHasFired[client])
    {
        return false;
    }

    buttons |= IN_ATTACK;
    g_TriggerReleasePending[client] = true;
    g_TriggerHasFired[client] = true;
    return true;
}

bool IsTriggerWeaponReady(int client)
{
    int activeWeapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
    if (activeWeapon <= MaxClients || !IsValidEdict(activeWeapon))
    {
        return false;
    }

    char className[64];
    GetEntityClassname(activeWeapon, className, sizeof(className));

    if (StrContains(className, "weapon_knife", false) == 0
        || StrContains(className, "grenade", false) != -1
        || StrEqual(className, "weapon_c4", false)
        || StrEqual(className, "weapon_molotov", false)
        || StrEqual(className, "weapon_incgrenade", false)
        || StrEqual(className, "weapon_flashbang", false)
        || StrEqual(className, "weapon_decoy", false)
        || StrEqual(className, "weapon_healthshot", false))
    {
        return false;
    }

    if (!IsWeaponAllowedByTriggerFilter(className))
    {
        return false;
    }

    if (HasEntProp(activeWeapon, Prop_Send, "m_iClip1")
        && GetEntProp(activeWeapon, Prop_Send, "m_iClip1") <= 0)
    {
        return false;
    }

    if (HasEntProp(activeWeapon, Prop_Send, "m_bInReload")
        && GetEntProp(activeWeapon, Prop_Send, "m_bInReload") != 0)
    {
        return false;
    }

    return true;
}

bool IsWeaponAllowedByTriggerFilter(const char[] className)
{
    int filter = g_CvarTriggerWeaponFilter.IntValue;
    if (filter == 0)
    {
        return true;
    }

    bool isPistol = StrEqual(className, "weapon_glock", false)
        || StrEqual(className, "weapon_hkp2000", false)
        || StrEqual(className, "weapon_usp_silencer", false)
        || StrEqual(className, "weapon_p250", false)
        || StrEqual(className, "weapon_deagle", false)
        || StrEqual(className, "weapon_elite", false)
        || StrEqual(className, "weapon_fiveseven", false)
        || StrEqual(className, "weapon_tec9", false)
        || StrEqual(className, "weapon_cz75a", false)
        || StrEqual(className, "weapon_revolver", false);

    bool isSniper = StrEqual(className, "weapon_awp", false)
        || StrEqual(className, "weapon_ssg08", false)
        || StrEqual(className, "weapon_scar20", false)
        || StrEqual(className, "weapon_g3sg1", false);

    if (filter == 1)
    {
        return isPistol;
    }
    if (filter == 2)
    {
        return isSniper;
    }

    return !isPistol && !isSniper;
}

int GetBotUnderCrosshair(int client, const float viewAngles[3])
{
    int clientTeam = GetClientTeam(client);
    if (clientTeam < 2)
    {
        return -1;
    }

    float eyePosition[3];
    GetClientEyePosition(client, eyePosition);
    TR_TraceRayFilter(
        eyePosition,
        viewAngles,
        MASK_SHOT,
        RayType_Infinite,
        TraceFilter_IgnoreShooter,
        client
    );

    if (!TR_DidHit())
    {
        return -1;
    }

    int target = TR_GetEntityIndex();
    bool teammatesAreEnemies = g_CvarTeammatesAreEnemies != null
        && g_CvarTeammatesAreEnemies.BoolValue;

    if (target <= 0
        || target > MaxClients
        || !IsClientInGame(target)
        || !IsPlayerAlive(target)
        || !IsFakeClient(target)
        || GetClientTeam(target) < 2
        || (GetClientTeam(target) == clientTeam && !teammatesAreEnemies))
    {
        return -1;
    }

    return target;
}

void ResetTriggerState(int client)
{
    g_TriggerTarget[client] = -1;
    g_TriggerReadyAt[client] = 0.0;
    g_TriggerReleasePending[client] = false;
    g_TriggerHasFired[client] = false;
}

int FindBestBotTarget(int client, const float currentAngles[3], float resultAngles[3])
{
    if (GetClientTeam(client) < 2)
    {
        return -1;
    }

    float now = GetGameTime();
    if (g_AimTarget[client] != -1)
    {
        float currentFov;
        if (BuildTargetAngles(client, g_AimTarget[client], currentAngles, resultAngles, true, currentFov))
        {
            return g_AimTarget[client];
        }

        g_AimTarget[client] = -1;
        g_TargetSequence[client]++;
        g_NextTargetAcquireAt[client] = now + g_CvarTargetSwitchDelay.FloatValue;
        return -1;
    }

    if (now < g_NextTargetAcquireAt[client])
    {
        return -1;
    }

    float eyePosition[3];
    GetClientEyePosition(client, eyePosition);

    int bestTarget = -1;
    float bestMetric = 99999999.0;
    int selectionMode = g_CvarTargetSelection.IntValue;
    int candidates[MAXPLAYERS + 1];
    int candidateCount = 0;

    for (int target = 1; target <= MaxClients; target++)
    {
        if (!IsEnemyBotForClient(client, target))
        {
            continue;
        }

        float candidateAngles[3];
        float targetFov;
        if (!BuildTargetAngles(client, target, currentAngles, candidateAngles, false, targetFov))
        {
            continue;
        }

        if (selectionMode == 2)
        {
            candidates[candidateCount++] = target;
            continue;
        }

        float metric = targetFov;
        if (selectionMode == 1)
        {
            float targetPosition[3];
            GetTargetAimPosition(client, target, false, targetPosition);
            metric = GetVectorDistance(eyePosition, targetPosition);
        }

        if (metric < bestMetric)
        {
            bestMetric = metric;
            bestTarget = target;
        }
    }

    if (selectionMode == 2 && candidateCount > 0)
    {
        bestTarget = candidates[GetRandomInt(0, candidateCount - 1)];
    }

    if (bestTarget == -1)
    {
        // Avoid repeating a full target scan on every command tick when no Bot
        // is currently eligible.
        g_NextTargetAcquireAt[client] = now + 0.05;
        return -1;
    }

    g_AimTarget[client] = bestTarget;
    g_RandomHitboxChoice[client] = ResolveAimHitbox(client, bestTarget, false);
    g_TargetSequence[client]++;

    float finalFov;
    if (!BuildTargetAngles(client, bestTarget, currentAngles, resultAngles, true, finalFov))
    {
        g_AimTarget[client] = -1;
        g_NextTargetAcquireAt[client] = now + g_CvarTargetSwitchDelay.FloatValue;
        return -1;
    }

    return bestTarget;
}

bool BuildTargetAngles(
    int client,
    int target,
    const float currentAngles[3],
    float resultAngles[3],
    bool useLockedHitbox,
    float &targetFov
)
{
    if (!IsEnemyBotForClient(client, target))
    {
        return false;
    }

    float eyePosition[3];
    float targetPosition[3];
    GetClientEyePosition(client, eyePosition);
    GetTargetAimPosition(client, target, useLockedHitbox, targetPosition);

    if (g_CvarVisibleOnly.BoolValue && !HasLineOfSight(client, target, eyePosition, targetPosition))
    {
        return false;
    }

    float direction[3];
    MakeVectorFromPoints(eyePosition, targetPosition, direction);
    GetVectorAngles(direction, resultAngles);
    resultAngles[2] = 0.0;

    float pitchDelta = AngleDifference(resultAngles[0], currentAngles[0]);
    float yawDelta = AngleDifference(resultAngles[1], currentAngles[1]);
    targetFov = SquareRoot(pitchDelta * pitchDelta + yawDelta * yawDelta);
    return targetFov <= g_CvarFov.FloatValue;
}

void GetTargetAimPosition(int client, int target, bool useLockedHitbox, float position[3])
{
    GetClientEyePosition(target, position);
    int hitbox = ResolveAimHitbox(client, target, useLockedHitbox);
    if (hitbox == 1)
    {
        position[2] -= 18.0;
    }
}

int ResolveAimHitbox(int client, int target, bool useLockedHitbox)
{
    int configured = g_CvarAimHitbox.IntValue;
    if (configured != 2)
    {
        return configured;
    }

    if (useLockedHitbox && g_AimTarget[client] == target)
    {
        return g_RandomHitboxChoice[client];
    }

    return (client + target + g_TargetSequence[client]) % 2;
}

bool IsEnemyBotForClient(int client, int target)
{
    if (target <= 0
        || target > MaxClients
        || !IsClientInGame(target)
        || !IsPlayerAlive(target)
        || !IsFakeClient(target)
        || GetClientTeam(target) < 2)
    {
        return false;
    }

    bool teammatesAreEnemies = g_CvarTeammatesAreEnemies != null
        && g_CvarTeammatesAreEnemies.BoolValue;
    return GetClientTeam(target) != GetClientTeam(client) || teammatesAreEnemies;
}

void ResetAimState(int client)
{
    g_AimTarget[client] = -1;
    g_RandomHitboxChoice[client] = 0;
    g_NextTargetAcquireAt[client] = 0.0;
}

bool HasLineOfSight(int client, int target, const float start[3], const float end[3])
{
    float direction[3];
    float traceEnd[3];
    MakeVectorFromPoints(start, end, direction);
    NormalizeVector(direction, direction);
    ScaleVector(direction, 12.0);
    AddVectors(end, direction, traceEnd);

    TR_TraceRayFilter(start, traceEnd, MASK_SHOT, RayType_EndPoint, TraceFilter_IgnoreShooter, client);
    return TR_DidHit() && TR_GetEntityIndex() == target;
}

public bool TraceFilter_IgnoreShooter(int entity, int contentsMask, any shooter)
{
    return entity != shooter;
}

void ApplyRecoilCompensation(int client, float targetAngles[3])
{
    if (!g_CvarRecoilCompensation.BoolValue
        || !HasEntProp(client, Prop_Send, "m_aimPunchAngle"))
    {
        return;
    }

    float punch[3];
    GetEntPropVector(client, Prop_Send, "m_aimPunchAngle", punch);

    float recoilScale = 2.0;
    if (g_CvarWeaponRecoilScale != null)
    {
        recoilScale = g_CvarWeaponRecoilScale.FloatValue;
    }

    targetAngles[0] = NormalizeAngle(targetAngles[0] - punch[0] * recoilScale);
    targetAngles[1] = NormalizeAngle(targetAngles[1] - punch[1] * recoilScale);
}

bool IsOfflineBotSession(int client, bool notify)
{
    if (IsDedicatedServer())
    {
        if (notify)
        {
            PrintToChat(client, "\x04[锁头]\x01 已拒绝：不支持专用服务器。");
        }
        return false;
    }

    int humanCount = 0;
    for (int i = 1; i <= MaxClients; i++)
    {
        if (IsClientInGame(i)
            && !IsFakeClient(i)
            && !IsClientSourceTV(i)
            && !IsClientReplay(i))
        {
            humanCount++;
        }
    }

    if (humanCount != 1)
    {
        if (notify)
        {
            PrintToChat(client, "\x04[锁头]\x01 已拒绝：对局中必须恰好只有一名真人玩家。");
        }
        return false;
    }

    return true;
}

float AngleDifference(float destination, float source)
{
    return NormalizeAngle(destination - source);
}

float NormalizeAngle(float angle)
{
    while (angle > 180.0)
    {
        angle -= 360.0;
    }

    while (angle < -180.0)
    {
        angle += 360.0;
    }

    return angle;
}
