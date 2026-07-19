#include <sourcemod>
#include <sdktools>

#pragma semicolon 1
#pragma newdecls required

public Plugin myinfo =
{
    name = "单机 Bot 锁头",
    author = "OpenAI",
    description = "仅限单机 Bot 对局使用的锁头练习插件",
    version = "1.5.1",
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
ConVar g_CvarWeaponRecoilScale;
ConVar g_CvarTeammatesAreEnemies;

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
    RegConsoleCmd("sm_suotou", Command_ToggleHeadlock, "切换单机 Bot 锁头开关。");
    RegConsoleCmd("sm_suotou_menu", Command_OpenMenu, "打开中文锁头设置菜单。");
    HookEvent("player_spawn", Event_PlayerSpawn, EventHookMode_Post);

    AutoExecConfig(true, "bot_headlock");
    CreateTimer(0.20, Timer_RadarReveal, _, TIMER_REPEAT);
    LogMessage("Offline Bot Headlock v1.5.1 loaded.");

    for (int client = 1; client <= MaxClients; client++)
    {
        if (IsClientInGame(client) && !IsFakeClient(client))
        {
            g_HeadlockEnabled[client] = g_CvarAutoEnable.BoolValue;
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
    }

    if (!g_HasAnnounced[client])
    {
        g_HasAnnounced[client] = true;
        PrintToChat(client, "\x04[锁头 1.5.1]\x01 已就绪，功能默认关闭；输入 !botmenu 打开设置。");
        PrintHintText(client, "锁头 1.5.1 已就绪（默认关闭）\n输入 !botmenu 打开设置");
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
    PrintToChat(client, "\x04[锁头]\x01 锁头已%s。", g_HeadlockEnabled[client] ? "开启" : "关闭");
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
    PrintToChat(client, "\x04[锁头]\x01 锁头已开启。");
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

void ShowBotLockMenu(int client)
{
    char rangeName[32];
    char modeName[64];
    GetRangeName(rangeName, sizeof(rangeName));
    GetActivationName(modeName, sizeof(modeName));

    char title[192];
    Format(
        title,
        sizeof(title),
        "锁头 1.5.1 设置\n状态：%s | 范围：%s\n触发：%s | 扳机：%s",
        g_HeadlockEnabled[client] ? "开启" : "关闭",
        rangeName,
        modeName,
        g_CvarTriggerEnable.BoolValue ? "开启" : "关闭"
    );

    Menu menu = new Menu(MenuHandler_BotLock);
    menu.SetTitle(title);

    char item[64];
    Format(item, sizeof(item), "%s锁头", g_HeadlockEnabled[client] ? "关闭" : "开启");
    menu.AddItem("toggle", item);

    Format(item, sizeof(item), "锁定范围：%s", rangeName);
    menu.AddItem("range", item);

    Format(item, sizeof(item), "触发方式：%s", modeName);
    menu.AddItem("activation", item);

    Format(item, sizeof(item), "平滑度：%.1f", g_CvarSmooth.FloatValue);
    menu.AddItem("smooth", item);

    Format(item, sizeof(item), "允许隔墙锁定：%s", g_CvarVisibleOnly.BoolValue ? "关闭" : "开启");
    menu.AddItem("visible", item);

    Format(item, sizeof(item), "雷达透视：%s", g_CvarRadarReveal.BoolValue ? "开启" : "关闭");
    menu.AddItem("radar", item);

    Format(item, sizeof(item), "自动扳机：%s（延迟 %.2f 秒）", g_CvarTriggerEnable.BoolValue ? "开启" : "关闭", g_CvarTriggerDelay.FloatValue);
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
                PrintToChat(client, "\x04[锁头]\x01 锁头已关闭。");
            }
            else if (IsOfflineBotSession(client, true))
            {
                g_HeadlockEnabled[client] = true;
                g_ManualChoice[client] = true;
                g_GuardWarned[client] = false;
                PrintToChat(client, "\x04[锁头]\x01 锁头已开启。");
            }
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
        else if (StrEqual(info, "visible"))
        {
            g_CvarVisibleOnly.BoolValue = !g_CvarVisibleOnly.BoolValue;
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

void PrintBotStatus(int client)
{
    char rangeName[32];
    char modeName[64];
    GetRangeName(rangeName, sizeof(rangeName));
    GetActivationName(modeName, sizeof(modeName));

    PrintToChat(
        client,
        "\x04[锁头]\x01 %s | 范围：%s | 触发：%s | 平滑：%.1f | 雷达：%s | 扳机：%s",
        g_HeadlockEnabled[client] ? "开启" : "关闭",
        rangeName,
        modeName,
        g_CvarSmooth.FloatValue,
        g_CvarRadarReveal.BoolValue ? "开启" : "关闭",
        g_CvarTriggerEnable.BoolValue ? "开启" : "关闭"
    );
    PrintToConsole(client, "[锁头] 允许隔墙锁定：%d | 后坐力补偿：%d | 自动扳机延迟：%.2f 秒", g_CvarVisibleOnly.BoolValue ? 0 : 1, g_CvarRecoilCompensation.IntValue, g_CvarTriggerDelay.FloatValue);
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
    if (!g_CvarEnable.BoolValue
        || (!g_HeadlockEnabled[client] && !g_CvarTriggerEnable.BoolValue))
    {
        return Plugin_Continue;
    }

    // Deathmatch calls this forward while the player is dead or waiting to
    // respawn. Pause during that state, but do not turn the feature off.
    if (!IsPlayerAlive(client))
    {
        return Plugin_Continue;
    }

    if (!IsOfflineBotSession(client, !g_GuardWarned[client]))
    {
        g_GuardWarned[client] = true;
        g_HeadlockEnabled[client] = false;
        g_CvarTriggerEnable.BoolValue = false;
        ResetTriggerState(client);
        return Plugin_Continue;
    }

    bool changed = false;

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
    }

    if (now < g_TriggerReadyAt[client])
    {
        return false;
    }

    buttons |= IN_ATTACK;
    g_TriggerReleasePending[client] = true;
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
}

int FindBestBotTarget(int client, const float currentAngles[3], float resultAngles[3])
{
    int clientTeam = GetClientTeam(client);
    if (clientTeam < 2)
    {
        return -1;
    }

    float eyePosition[3];
    GetClientEyePosition(client, eyePosition);

    int bestTarget = -1;
    float bestFov = g_CvarFov.FloatValue;
    bool teammatesAreEnemies = g_CvarTeammatesAreEnemies != null
        && g_CvarTeammatesAreEnemies.BoolValue;

    for (int target = 1; target <= MaxClients; target++)
    {
        if (!IsClientInGame(target)
            || !IsPlayerAlive(target)
            || !IsFakeClient(target)
            || GetClientTeam(target) < 2
            || (GetClientTeam(target) == clientTeam && !teammatesAreEnemies))
        {
            continue;
        }

        float headPosition[3];
        GetClientEyePosition(target, headPosition);

        if (g_CvarVisibleOnly.BoolValue && !HasLineOfSight(client, target, eyePosition, headPosition))
        {
            continue;
        }

        float direction[3];
        MakeVectorFromPoints(eyePosition, headPosition, direction);

        float candidateAngles[3];
        GetVectorAngles(direction, candidateAngles);
        candidateAngles[2] = 0.0;

        float pitchDelta = AngleDifference(candidateAngles[0], currentAngles[0]);
        float yawDelta = AngleDifference(candidateAngles[1], currentAngles[1]);
        float targetFov = SquareRoot(pitchDelta * pitchDelta + yawDelta * yawDelta);

        if (targetFov < bestFov)
        {
            bestFov = targetFov;
            bestTarget = target;
            resultAngles[0] = candidateAngles[0];
            resultAngles[1] = candidateAngles[1];
            resultAngles[2] = 0.0;
        }
    }

    return bestTarget;
}

bool HasLineOfSight(int client, int target, const float start[3], const float end[3])
{
    TR_TraceRayFilter(start, end, MASK_SHOT, RayType_EndPoint, TraceFilter_IgnoreShooter, client);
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
