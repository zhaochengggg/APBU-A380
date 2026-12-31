# FlightDeck R13 移植清单

对照基线为[本项目 R13](https://github.com/zhaochengggg/APBU-A380/commit/615f62a85d8afbaf19104ea2c30a1423662bae96)和 [BIT-ZY 发布的 FlightDeck R13](https://github.com/BIT-ZY/APBU-A380-FlightDeck/tree/000d6f49352aa179d261279ac44cf7382236916b)。两棵源码树有 19 个文件不同。已对照发布包内的 crew.lua，确认其中的 cockpit、flight、operations、hold、cabinOps 和 multiplayer 六段 Lua 与该标签一致。两边的 native 源码和 01、02 快照相同。

## 已移入本地 R14

| 部分 | 实际处理 |
| --- | --- |
| 左右驾驶位主飞行屏 | 复用 [BIT-ZY 的动态纹理、姿态盘及速度高度带](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/src/cockpit.lua)。每台机器独立绘制一张纹理，两座各有主屏和侧屏，新增面无碰撞。两边垂速文字分别向外移，避开握杆的手。 |
| 原版系统文字 | 直接读取 TJPlane.Screens 第一块的本地化文本。将换行替换成空格，保留原文、优先级和操作提示。断电时清屏。F8 原先把两侧停转都称为“发动机故障”，现复用同一读数。 |
| 进近与 AP | 只读航向、高度、升降率、起落架、襟翼、油门、油量以及原版 AP 已接通的目标。跑道距离取 DestX−X，中线偏移取 Y，指针表示飞机在哪一侧。保留原版飞控和接地判定。 |
| 气象与载荷 | 画出当前合同 Cells 在跑道方向前方 16 公里半圆内的边界。PAX 按已登机座号去重，CARGO 统计实际绑好的物品，FLOOR 和 RACK 分别计地绑与矮架占格。四格钢琴计 1 件、4 格。 |
| 联机 | 各端取游戏本身同步的数据和本机单位设置。未添加站点、按键或额外广播。联机包仍按 Lua 与 DLL 校验值匹配版本。 |

## 尚未采用，可按编号选

下表仅列候选项，均未装入 R14。建议优先讨论 01、02、03。所有行都可以单独放弃。

| 编号 | Fork 的变化 | 建议与理由 |
| --- | --- | --- |
| 01 | 联机启动器增加单人按钮，选模式后提前显示两段版本号 | 值得采用。单人按钮走本机房间，保留现有独立单机入口。 |
| 02 | 左右座视野回归、仪表测试、Windows 自动打包 | 值得采用检查方法。按本机原有风挡建立基线，工作流改为自己的仓库，产物先供内部测试。 |
| 03 | 起飞构型清单和未绑货提醒 | 可以试做只读页。托运与货运沿用 F8 的原生货单核对，避免另设放行条件。 |
| 04 | 四区配载图、重量和重心指示 | 可单独做按区域显示实际占座与货格的图。原 Fork 用每人 84 千克、空机 7800 千克及自建货重表估重，起飞冻结。建议舍弃这些重量和偏载阈值。 |
| 05 | 航路点、绕飞方向、山脊、积冰和剩油预测，Windows 语音播报 | 可先考虑只显示原生航点与积冰量。预测、阈值提示及语音单独评估。 |
| 06 | 自定下滑道、参考速度、稳定进近评分、拉平提示 | 暂缓。参考点取跑道入口后 140 米，远段另有压缩斜率，山区地形尚未验证。 |
| 07 | AP 预选、垂速保持、自动油门、自动进近和强制断开 | 暂缓，会改写航向、高度、油门和 AP。还带来 Insert、Page Up、Page Down、Delete 等输入。 |
| 08 | 自动管制口令、End 复诵、限时任务和漏答记录 | 建议保持关闭，属于新增玩法。 |
| 09 | 三档难度、模拟故障、F2 处置和额外故障播报 | 建议保持关闭。会另造油路渗漏、自动驾驶跳闸、备用电源过热，并产生独立处置条件。 |
| 10 | 重心引起手飞漂移、载重额外耗油、F3 经济模式 | 建议保持关闭。会直接改变横滚、俯仰、燃油和油门，经济巡航限推力输入至 72%。 |
| 11 | 着陆分、舒适度、任务、等级、XP 与独立生涯文件 | 建议保持关闭，避免两套评价和进度。 |
| 12 | 上移前风挡、合并玻璃、收窄窗柱、深色顶衬和机头曲面调整 | 保留我方机体。若另做视野方案，需要连同鸟击位置、碰撞和双座视野一起复查。 |
| 13 | 额外 7 个按键站点、78 列仪表广播、独立运行目录和轮询 | 保留现有联机实现。只有采用额外控制功能时才重新评估同步需求。 |

### 对照入口

机体见 [geometry.js](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/A380-Studio/src/geometry.js#L361-L479) 和 [interior.mjs](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/bridge/interior.mjs#L189-L249)。玩法见 [flight.lua](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/src/flight.lua) 和 [operations.lua](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/src/operations.lua)。联机见 [multiplayer.lua](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/src/multiplayer.lua) 和 [start.ps1](https://github.com/BIT-ZY/APBU-A380-FlightDeck/blob/000d6f49352aa179d261279ac44cf7382236916b/APBU-A380/CabinLab/multiplayer/start.ps1)。
