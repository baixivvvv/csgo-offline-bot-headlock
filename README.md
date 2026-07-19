# CS:GO 单机 Bot 锁头练习插件

一个仅面向旧版 CS:GO（Source 1）本地 Bot 对局的 SourceMod 练习插件。当前版本：`1.6.0`。

> 不支持 Counter-Strike 2。本插件拒绝专用服务器，并要求对局中恰好只有一名真人玩家；所有锁定与雷达目标必须是 Bot。

## 主要功能

- 锁定敌方 Bot 头部，可选择左键、右键或自动辅助触发。
- 15°、45°、90°、180°、360° 五档锁定范围。
- 1–30 平滑度与后坐力补偿。
- 自动辅助模式支持鼠标挣脱，停止移动鼠标约 0.35 秒后重新捕获目标。
- 雷达透视：敌方 Bot 在墙后也会显示在雷达上。
- 自动扳机：准星真正指向可见的敌方 Bot 时自动开火，支持设置反应延迟。
- 自动扳机支持单发/连续模式，以及全部枪械、手枪、狙击枪和主武器筛选。
- 支持头部、胸部或随机击打部位。
- 支持准星最近、距离最近和范围内随机三种目标选择规则。
- 支持目标切换延迟，减少击杀后瞬间跳向下一个 Bot。
- 提供精准练习、娱乐模式和可长期保存的自定义预设。
- 支持死亡竞赛重生和“队友也是敌人”模式。
- 中文设置菜单、中文聊天提示及拼音指令。
- 首次启动时锁头、雷达、自动扳机和后坐力补偿全部默认关闭，需要时再从菜单开启。

## 1.6.0 更新

- 修复自动扳机开启时 Bot 也可能进入真人指令处理路径的问题。
- 使用粘性目标代替每帧重新选人，减少目标抖动和偶发无响应。
- 延长可见性射线的目标端点，降低模型边缘被错误判断为不可见的概率。
- 新增配置预设、击打部位、目标选择、切换延迟及完整自动扳机子菜单。

## 安全限制

插件只会在同时满足以下条件时工作：

1. 运行在本地监听服务器，而不是专用服务器。
2. 服务器内恰好只有一名真人玩家。
3. 锁定目标是敌方 Bot；真人玩家永远不会成为目标。

如果第二名真人进入服务器，锁头功能会自动停止。

## 安装

### 使用编译好的插件

1. 为旧版 CS:GO 安装与游戏版本匹配的 [MetaMod:Source](https://www.sourcemm.net/) 和 [SourceMod](https://www.sourcemod.net/)。
2. 把仓库中的文件复制到游戏目录：

   ```text
   addons/sourcemod/plugins/bot_headlock.smx
      → csgo/addons/sourcemod/plugins/bot_headlock.smx

   cfg/sourcemod/bot_headlock.cfg
      → csgo/cfg/sourcemod/bot_headlock.cfg
   ```

3. 完全重启 CS:GO，进入本地 Bot 对局。
4. 出生时看到“锁头 1.6.0 已就绪（默认关闭）”即表示加载成功。

### 自行编译

把 `addons/sourcemod/scripting/bot_headlock.sp` 放进 SourceMod 的 `scripting` 目录，然后运行：

```text
spcomp.exe bot_headlock.sp -o../plugins/bot_headlock.smx
```

本项目使用 SourcePawn `1.11.0.6956` 编译验证。

## 使用方法

在游戏聊天框输入：

```text
!botmenu
```

中文菜单可以调整开关、预设、范围、触发方式、平滑度、击打部位、目标选择、切换延迟、可见目标限制、后坐力补偿、雷达透视及自动扳机。

### 快捷指令

| 指令 | 作用 |
| --- | --- |
| `!botmenu` | 打开中文设置菜单 |
| `!suotou_menu` | 打开中文设置菜单（拼音别名） |
| `!botlock` / `!suotou` | 切换锁头开关 |
| `!botlock_on` | 开启锁头 |
| `!botlock_off` | 关闭锁头，重生后保持关闭 |
| `!botrange full` | 设置全范围 360° |
| `!botrange 45` | 设置 45° 锁定范围 |
| `!botmode fire` | 按住鼠标左键时锁定 |
| `!botmode right` | 按住鼠标右键时锁定 |
| `!botmode always` | 自动辅助；移动鼠标可挣脱 |
| `!botsmooth 1` | 瞬间锁定 |
| `!botsmooth 6` | 平滑跟随 |
| `!botradar` | 切换雷达透视 |
| `!botradar_on` | 开启雷达透视 |
| `!botradar_off` | 关闭雷达透视 |
| `!bottrigger` | 切换自动扳机 |
| `!bottrigger_on` | 开启自动扳机 |
| `!bottrigger_off` | 关闭自动扳机 |
| `!botpreset practice` | 应用精准练习预设 |
| `!botpreset fun` | 应用娱乐模式预设 |
| `!botpreset save` | 保存当前设置为自定义预设 |
| `!botpreset custom` | 载入自定义预设 |
| `!botlock_status` | 显示当前状态 |

## 配置说明

配置文件位于 `csgo/cfg/sourcemod/bot_headlock.cfg`。

| 配置项 | 默认值 | 说明 |
| --- | ---: | --- |
| `sm_bot_headlock_enable` | `1` | 插件总开关 |
| `sm_bot_headlock_auto_enable` | `0` | 进入单人 Bot 对局时默认不自动开启 |
| `sm_bot_headlock_fov` | `360` | 锁定范围，1–360° |
| `sm_bot_headlock_smooth` | `1` | 平滑度，1 为瞬间锁定 |
| `sm_bot_headlock_activation` | `1` | 0=自动辅助，1=左键，2=右键 |
| `sm_bot_headlock_visible_only` | `1` | 只锁定直接可见的 Bot |
| `sm_bot_headlock_recoil_compensation` | `0` | 后坐力补偿，默认关闭 |
| `sm_bot_headlock_radar` | `0` | 雷达透视，默认关闭 |
| `sm_bot_headlock_manual_override_time` | `0.35` | 自动辅助模式的鼠标挣脱时间 |
| `sm_bot_headlock_trigger` | `0` | 自动扳机开关，默认关闭 |
| `sm_bot_headlock_trigger_delay` | `0.08` | 自动扳机反应延迟，单位为秒 |
| `sm_bot_headlock_trigger_mode` | `0` | 0=单发，1=连续 |
| `sm_bot_headlock_trigger_weapons` | `0` | 0=全部，1=手枪，2=狙击枪，3=主武器 |
| `sm_bot_headlock_switch_delay` | `0.15` | 目标失效后的切换等待时间 |
| `sm_bot_headlock_hitbox` | `0` | 0=头部，1=胸部，2=随机 |
| `sm_bot_headlock_target_selection` | `0` | 0=准星最近，1=距离最近，2=随机 |

## 常见问题

### 没有出现就绪提示

打开开发者控制台检查：

```text
meta list
sm plugins list
sm plugins errors
```

### 能打开菜单但没有锁定

- 确认目标是 Bot，而不是真人玩家。
- “仅锁定可见目标”开启时，墙后的 Bot 不会成为锁头目标。
- 左键模式必须按住鼠标左键才会触发。
- 小范围模式需要先把准星靠近目标。
- 在菜单或 `!botlock_status` 中确认锁头本身已经开启；1.6.0 默认关闭全部辅助功能。
- 目标失效后会按照“目标切换延迟”等待一小段时间再选择下一个 Bot。

### 自动辅助妨碍转动视角

移动鼠标会立即释放锁定。可在配置中增大：

```text
sm_bot_headlock_manual_override_time "0.60"
```

## 项目文件

```text
addons/sourcemod/scripting/bot_headlock.sp  SourcePawn 源码
addons/sourcemod/plugins/bot_headlock.smx   已编译插件
cfg/sourcemod/bot_headlock.cfg              默认配置
csgo-bot-headlock-source.zip                源码压缩包
```

## 说明

- 插件通过 SourceMod 服务器 API 工作，不向游戏进程注入 DLL。
- 枪械散布仍遵循游戏规则；后坐力补偿只修正 `m_aimPunchAngle`。
- 仅建议在个人离线练习环境使用。
