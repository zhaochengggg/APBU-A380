# R16.3 驾驶舱移植清单

对照基线为[本项目 R13](https://github.com/zhaochengggg/APBU-A380/commit/615f62a85d8afbaf19104ea2c30a1423662bae96)和 [BIT-ZY 发布的 FlightDeck R13](https://github.com/BIT-ZY/APBU-A380-FlightDeck/tree/000d6f49352aa179d261279ac44cf7382236916b)。两棵源码树有 19 个文件不同。已对照发布包内的 crew.lua，确认其中的 cockpit、flight、operations、hold、cabinOps 和 multiplayer 六段 Lua 与该标签一致。两边的 native 源码和 01、02 快照相同。

## 仪表台

两侧各有主飞行屏、四区配载图、进近屏和 WX 气象屏，中间共用一块飞控预选与管制面板。九块屏沿用 [BIT-ZY 的面板位置和贴图布局](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/src/cockpit.lua)，用一张 2048 × 1024 动态纹理绘制。保留本项目原有机体、原生航图、警告灯和开关。新增表面没有碰撞。

故障名称、处置提示和播报由原游戏负责。左右主屏、F8 和可选语音均不转述故障。断电清屏。两端各自读取原生飞行状态、旅客和货物。速度用节，高度用米，垂速用米/秒。玩法与按键见[驾驶舱说明](../APBU-A380/CabinLab/multiplayer/README.md#r163-驾驶舱)。

## 逐项决定

| 编号 | 内容 | R16.3 处理 |
| --- | --- | --- |
| 01 | 单人入口与版本核对 | 选 4 在本机建房，启动时显示 Lua 和原生组件版本号。保留源码单机入口。 |
| 02 | 视野、仪表测试和 Windows 自动打包 | 按原 R13 风挡检查双座视线和九个面板。主分支和手动工作流检查后构建，只有手动选择上传才会发布工作流附件。 |
| 03 | 起飞构型和货物检查 | 读取轮、门、引擎等原生状态，未绑货与 F8 查同一份货单，提示不改变放行条件。 |
| 04 | 四区配载图 | 按实际登机座号和绑好的物品统计，跨格货按占格中心归区。去掉估重、起飞冻结及重心阈值。 |
| 05 | 航路与语音 | 读取航点、气象区、山脊和积冰。绕飞和余油预测只供参考。Windows 本机语音默认关闭。 |
| 06 | 进近和拉平提示 | 下滑道近端参考点在入口后 140 米。显示中线、高差、速度、轮翼和稳定性。沿用原生接地判定。 |
| 07 | AP 预选、垂速、自动油门和 APP | 滚轮预选，中键确认，右键解除。V/S 向已确认的 ALT 收敛，平飞取当前高度。SPD 可在手飞时单独使用。APP 需要原生 AP、下降阶段和地形检查，原版 AP 在距目的地 9 公里时会断开。R16.3 只将接通和断开的距离限制改为 1 公里，保留 APP 的 100 米高度限制。 |
| 08 | 管制 | 倒计时内按 End 复诵，再完成对应条件。漏答计入独立报告。 |
| 09 | 三档难度、模拟故障和 F2 处置 | 不采用。沿用原生故障、修复动作和报警文字。 |
| 10 | 重心漂移、额外耗油和 F3 经济模式 | 不采用。保留原有飞行参数和油耗。 |
| 11 | 着陆分、舒适度、任务、等级和 XP | 记录到房主或单人的独立生涯文件。完成目标加 20 XP，不改原生票款、交付或存档。 |
| 12 | 上移风挡、合并玻璃、改窗柱、顶衬和机头 | 不采用。打包后与本项目 R13 逐行比较，225 条机体绘制指令一致。 |
| 13 | 另加 7 个按键站点、78 列广播和独立目录 | 不采用这套传输和目录结构。保留已有房间通道和副本目录，复用原有交互编号，预选值和报告共享见下。 |

## 第 13 项如何影响联机

例如副驾调高预选高度，房主要验证操作者并处理按键，再让两边看到同一目标。Fork 给 F2、F3、Insert、Page Up、Page Down、Delete、End 各生成一个隐藏的交互站点，房主将飞行状态、控制和任务等 78 列数据打包同步。

R16.3 复用已有 25 个顶柜交互编号。玩家坐在驾驶座时无法站着操作顶柜，房主按角色和座位区分用途。5 个键盘指令保留原编号，另有 8 个有方向的滚轮指令、7 个中键确认和 5 个右键解除。鼠标每次直接指定操作项，瞄准位置留在本机。房主接收和执行时分别检查驾驶座、角色和指令时效，对滚轮突发输入按操作者限频。

语音开关仅本机有效。原生速度、高度、姿态、货位和气象区仍从游戏读取。已有房间站点的 Detail 字段补发预选、辅助模式、显示文字和语音事件。D2 共 21 列，增加已确认的目标高度和正在预选的项目标记，速度统一传整数节。正常每 0.1 秒检查变化，有队友且内容改变才发，语音事件可提前更新。全员使用同版包。

### 对照入口

机体见 [geometry.js](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/A380-Studio/src/geometry.js#L361-L479) 和 [interior.mjs](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/bridge/interior.mjs#L189-L249)。玩法见 [flight.lua](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/src/flight.lua) 和 [operations.lua](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/src/operations.lua)。联机见 [multiplayer.lua](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/src/multiplayer.lua) 和 [start.ps1](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/multiplayer/start.ps1)。
