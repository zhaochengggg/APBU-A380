# A380 CabinLab

《胡闹航班》（All Passengers Buckle Up）双层 A380 Mod 与网页布局设计器。主力布局的两层客舱共 36 座，底层货舱可选地绑和矮架组合。你可以独自飞行，也可以和朋友分工检票、装货、驾驶和维修。

**main · R19 / 07**　[最新布局](layouts/07.json) 有 88 个地绑格和 4 个矮架格。支持航空箱、双节拖车和进近地形扫描，修正上舱机顶梯与剧烈机动后起身穿层。[从源码生成 07](#从源码打包) · [装箱操作](APBU-A380/CabinLab/multiplayer/README.md#r19-航空箱与双节拖车) · [验证记录](docs/native-review.md)。下方发布包仍为 R18 / 05。

## [R18 · 异星苏醒 Beta 1](https://github.com/zhaochengggg/APBU-A380/releases/tag/r18-beta1)

**仅支持 Windows 试玩版 27809580**。两包都用 05 布局，选一个下载即可。联机请全员使用同一份压缩包。

| 模式 | 玩法 | 下载 |
| --- | --- | --- |
| A380 Classic | 在原版地形上运营航班，使用九屏驾驶舱、双层客舱和独立货舱 | [普通版 ZIP](https://github.com/zhaochengggg/APBU-A380/releases/download/r18-beta1/A380-Classic-05-R18-beta1-27809580.zip) |
| A380 Awakening | 飞越大裂谷和环形山，躲避活星、吞星兽与虫洞巨手 | [异星版 ZIP](https://github.com/zhaochengggg/APBU-A380/releases/download/r18-beta1/A380-Awakening-05-R18-beta1-27809580.zip) |

1. 退出游戏，把下载的 ZIP 完整解压到单独的文件夹，双击 `A380-Multiplayer.cmd`。首次启动需要为每个模式预留一份游戏副本的空间。启动器会校验游戏版本并下载 UE4SS v4.0.0。
2. **单人选 4**。局域网房主选 2、队友选 3。Steam 好友房双方选 1，等同步完成再选航班。跨机 Steam 联机仍在测试中。
3. 第一次飞异星版，建议选白天、航程超过 35 公里的航班。自动驾驶不会躲避怪物。退出会结束本局，切换模式前请全员退出。

[开房与驾驶说明](APBU-A380/CabinLab/multiplayer/README.md) · [异星飞行指南](APBU-A380/CabinLab/multiplayer/Awake.md) · [网页设计器](#先看模型或改布局) · [反馈问题](https://github.com/zhaochengggg/APBU-A380/issues)

### 飞越裂谷

吞星兽盯上追你的活星时，趁它收拢八条腕，把飞机带离包围圈。留意机翼和腕尖之间的距离。虫洞里的巨手也可能把一颗新的活星放到前方。

![05 游戏实拍，吞星兽在裂谷上方合围活星](docs/screenshots/r18-awakening.png)

### 回到跑道

两种模式共用前移的驾驶位与新风挡。下图是 05 驾驶位接近 31 号跑道时的游戏画面。

![05 驾驶舱视角，31 号跑道入口和九屏仪表](docs/screenshots/r18-approach.png)

## 从源码打包

[A380 Studio](A380-Studio) 可编辑座椅、楼梯和货位。下方打包命令在仓库根目录执行，需要先安装[设计器依赖](#先看模型或改布局)、Python、Visual Studio C++ Build Tools 和 Windows SDK。前两条分别生成 07 普通版和异星版，后续命令用于保留的旧布局。输出在 `out/`，不含游戏文件和 UE4SS。

```powershell
python -B APBU-A380/CabinLab/bridge/package_mp.py --layout 07
python -B APBU-A380/CabinLab/bridge/package_mp.py --layout 07 --awake
python -B APBU-A380/CabinLab/bridge/package_mp.py --layout 05
python -B APBU-A380/CabinLab/bridge/package_mp.py --layout 05 --awake
python -B APBU-A380/CabinLab/bridge/package_mp.py --layout 02
python -B APBU-A380/CabinLab/bridge/package_mp.py --layout 06
python -B APBU-A380/CabinLab/bridge/package_mp.py --layout 06 --awake
```

| 可编辑布局 | 版本标记 | 主舱 + 上舱 | 货位 | 楼梯 |
|---|---|---|---|---|
| [02](layouts/02.json)（默认） | cd0b935328ca | 18 + 18 | 44 地绑 + 16 矮架 | 前直梯、后旋梯、机尾横向货梯 |
| [05](layouts/05.json)（座椅对齐） | 19e6344ce10b | 18 + 18 | 44 地绑 + 16 矮架 | 前后直梯、机尾横向货梯 |
| [06](layouts/06.json)（双侧地绑） | 15b130d348e5 | 18 + 18 | 88 地绑，无矮架 | 同 05 |
| [07](layouts/07.json)（双侧地绑加一组矮架） | dd37f5c5c3da | 18 + 18 | 88 地绑 + 4 矮架 | 同 05 |
| [01](layouts/01.json) | 8a4cf80552e8 | 8 + 18 | 44 地绑 + 16 矮架 | 前直梯、纵向货梯 |

06 仅调整 05 的底层货舱。两侧各有 22 列双排地绑位，中间留有 50 厘米通道。选择设计器「方案管理 → 06 · 双侧地绑货舱」即可查看。运行 `npm --prefix A380-Studio run build -- --06` 还会生成直接打开货舱的 `out/06/A380-Studio-06.html`。网页试装的货物不会带入游戏。07 保留 06 的双排地绑，并按保存的快照增加一组 2×2 矮架。使用 `npm --prefix A380-Studio run build -- --07` 可生成 `out/07/A380-Studio-07.html`。联机请所有人使用同一份游戏包。

快照只保存布局，不含游戏进度。05 保留早期名称“折返梯 · 8 + 12 座”，人数按实际座位部件计算。源码默认布局仍是 02。

[异星地形和事件](docs/awake.md) · [联机逻辑](APBU-A380/CabinLab/src/multiplayer.lua) · [验证记录](docs/native-review.md)

## 早期版本

R17 在登机柜台左前角增加「全部放行」。开始检票后空手瞄准按钮按 E，再按一次停止。自动放行不筛选旅客。

R16.3 将自动驾驶的禁用半径从 9 公里缩短到 1 公里。自动进近仍在高度 100 米或剩余 1 公里时交还操纵，以先到者为准。支持直接瞄准中央面板，滚轮预选、中键确认、右键解除。无需 Insert。手飞时，手动收油或加油会自动解除 SPD，保留速度预选值。

R15.1 移植了 [BIT-ZY FlightDeck R13](https://github.com/BIT-ZY/APBU-A380-FlightDeck/tree/000d6f49352aa179d261279ac44cf7382236916b) 的整套九屏仪表。左右各有主飞行屏、配载图、进近屏和气象屏，中央共用预选和管制面板。保留本项目 R13 风挡、原生航图、警告灯和操作件。故障由游戏原样播报与显示。主屏按 FlightDeck 的排版显示速度（节）、AP、航向和高度（米）。断电时熄屏。

[选 4 单人试飞、双座操作和 APP 接管条件](APBU-A380/CabinLab/multiplayer/README.md#r163-驾驶舱) · [移植清单和联机说明](docs/flightdeck-review.md)

R13 按原版幅度调整乱流。横滚和突发侧倾保留 45%，俯仰 65%，气穴下坠、垂直速度冲击和瞬时过载 70%，乱流直接触发的镜头震动 70%，舱内冲击 75%。天气强度和触发间隔沿用原版。

R12 封闭机头和风挡，按实际曲面生成碰撞。仪表台前缘和侧台接到窗下，保留原生仪表。F8 会同时在本地日志记录姿态球和挂载位置。

R11 调整空中操纵。手飞和自动驾驶的坡度转向倍率统一为 1.75。手飞横滚和俯仰响应系数分别为 4.0 和 4.6，横滚指令与回正一起缩至 62%，纵杆输入缩至 90%。地面转向、刹车、失速门槛和接地判定保持原样。

R10 适配巡航时的离座、回座和卡住复位。灭火器喷射及踩水判定使用实际楼板，保留楼梯开口。主舱进水和顶柜掉包只惊动主舱范围内的乘客。

R9 适配机舱进水、掉行李、客货舱起火、厨房火灾、物品泼洒、烟雾、雷击和鸟击等事件位置，修正客舱门吹脱后的门洞与原版修补板。所有人都要使用这次生成的同一份包。

R8 让马桶溢水和水渍跟随马桶位置，呕吐物落到乘客所在的客舱地板。保留游戏原有的事件触发条件和拖把清理规则。

R7 为每个货位分配固定编号。准星选择和原版装卸请求使用同一个编号。Mod 在游戏判断物品能否放下时换算附近的占用情况，游戏负责尺寸、转向、碰撞、装卸、动画和结算。已绑物品通过原版网络字段同步固定占格。房主和队友必须使用同一版，旧版不能混用。

## 先看模型或改布局

安装 Node.js 20.19+、npm 和 Python 3.11+。从仓库根目录运行以下命令，无需游戏文件。

```sh
cd A380-Studio
npm ci
npm test
npm run build
cd ..
python tests/check_runtime.py
python APBU-A380/CabinLab/bridge/launch.py --list
python APBU-A380/CabinLab/bridge/launch.py --version 02 --dest preview.local.lua
```

`python tests/check_runtime.py` 在临时目录编译四份布局，核对座位、门扇净空、绑货位置、货架可用空间、翼面支撑、梯口和启动脚本的模块顺序。此项检查无需启动游戏。在装有 Visual Studio x64 C++ 工具链的 Windows 上，运行 `python tests/check_runtime.py --native` 还会编译测试楼板遮挡、楼梯开口、离座及回座目标。货舱实机验证另见[隔离副本测试](tests/cargo/README.md)。

上面的 preview.local.lua 用于离线检查转换结果。实际游戏要使用下方的启动器，它会为所选布局编译原生适配组件。生成脚本只会写新文件，再次编译请换输出文件名。打开生成的 `A380-Studio/index.html`，导入 [02.json](layouts/02.json) 再编辑。网页初始样例与 02 不同。要给朋友共享修改，导出“可编辑方案 · JSON”，以新文件名放进 `layouts/`，例如 `03.json`。网页的本地保存不会自动提交到 Git。仓库版启动器只读这个目录。

## Windows 离线试玩

1. 将仓库克隆到无空格的路径。安装 Visual Studio 2022 Build Tools 的“使用 C++ 的桌面开发”和 Windows 11 SDK。准备自己安装的干净试玩版，根目录下应有 Engine 和 TrashJet。准备 [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) 中的 `UE4SS_v4.0.0.zip`。无需解压。
2. 在根目录运行下方命令。第一条只校验游戏版本和压缩包，第二条将游戏复制到 `APBU-A380/lab` 并配置加载器。预留一份完整游戏的磁盘空间。脚本拒绝覆盖现有副本。
3. 关闭其他游戏实例，双击 [A380-Snapshot.cmd](APBU-A380/A380-Snapshot.cmd) 默认加载 02，或用 [A380-Choose.cmd](APBU-A380/A380-Choose.cmd) 选择布局。选择器使用 Python 的 Tkinter。

```powershell
python prepare.py "D:\Games\APBU-Demo" "D:\Downloads\UE4SS_v4.0.0.zip" --check
python prepare.py "D:\Games\APBU-Demo" "D:\Downloads\UE4SS_v4.0.0.zip"
```

## 机舱操作

面向机头判断左右。**左键**拿放，**E** 互动，**Q** 主动放下。看准星旁游戏自带的操作提示。绑带、取件动作和音效由游戏处理。

| 要做什么 | 位置与操作 |
| --- | --- |
| 开货舱门 | 主舱左后门右边的黄色拉杆只控制底层货舱门。也可以从右后方的低坡道或货舱内，对准靠机尾一侧的把手按 E。对准主舱后门本身按 E 只开关后门。 |
| 放鸡笼和大件 | 站在底舱过道，拿货瞄准地面黄线。跟随游戏的左键提示绑好。鸡笼占 1 格，双格货由游戏按空位转向，钢琴要相邻的 2 × 2 格。钢琴可横过来，面向货物倒退拉进货舱。 |
| 放托运行李 | 对准矮货架的上格、下格或地绑位按左键。矮架只收适配的单格低货。02 和 05 共 60 格，06 仅有 88 个地绑格，07 另有 4 个矮架格。 |
| R19 航空箱 | 在牵引车附近左键拿箱，按住 E 收取附近的托运行李，每箱最多 8 件。对准车斗左键或 Q 放下，左键取走，在货舱占 2×2 个地绑格。移出地绑区后空手按 E 取出单件。 |
| 取货或松绑 | 空手左键取回整件。想让货物留在格子里，按 E 松绑。散货仍在对应格内时，再按 E 系紧。Q 放下的散货不会自动计作绑好。 |
| 放回登机包 | 抬头对准座位上方的空格按左键。游戏正常松手后，适配脚本把同一个包放进空格。包可以再取下来，颠簸时也可能掉出来。 |
| 开厕所门 | 对准门框上的小方按钮按 E。门会向旁边滑开，里面也有按钮。 |
| 上机翼 | 从主舱中段两排座位之间，找两侧各一扇有黄色扶手的出口。按 E 打开，走上翼面。靠近内侧发动机吊架，停机时找手柄，反复按 E 看原版进度。用锤子左键敲冰，用胶带对准漏油处按住左键。 |
| 上机顶 | 主舱工具柜取锤子。走到上舱后部竖梯或右翼靠近机身的黄梯。按 E 抓梯，按住 W 上爬、S 下爬，松开方向键停住，空格松手。到顶沿护栏走到天线，对准故障天线按 E。原路到梯口按 E 再按 S 下来。 |

货物被内排遮挡时，先取走挡在前面的货。起飞前确认货舱门和登机门均已关闭。飞行时原版的风、故障和自动驾驶脱开仍会发生，留意屏幕上方的提示。机翼只保留原机带阻挡作用的后缘短护栏。机顶走道有护栏。

## 载客与排查

- 启动选择器可设 1×、2× 或 3× 当日待检人数。快捷启动默认 3×，首日 9 人，次日 15 人。每日人数按座位数封顶，02 最多 36 人，01 最多 26 人。按原版逐人查验证件，可拒载。等乘客入座再关门。每次启动从本地源码构建适配组件，只适用于隔离副本和 27809580。
- 满座时游戏可能在最后几人离座前进入结算。保留原版等待时间，满载对照实测票款与托运各 36 / 36。
- F8 清点人数和货位，登机时 4 秒内再按一次查漏。竖梯仍需 W/S 控制。
- 在货舱楼梯卡住时，先按住移动键并按 F8 留下当时的状态。按 Q 放下货物，停稳后按 F10。只检查该楼梯两端的落脚点，均无空间时不移动。诊断写在本机 `lab/TrashJet/Binaries/Win64/ue4ss/UE4SS.log` 的 `MOVE_CHECK` 行。
- 行为原理、排查和本轮实测见[原版行为审查](docs/native-review.md)。四个发动机外观共用原来的两套动力逻辑。旧版操作仅供[历史对照](docs/runtime-checks.md)。

转换器在快照副本上添加两侧维修出口、右翼梯、机顶步道和翼上维修位。两份原布局及座位数保留。主舱机翼根部需要留出至少 74 厘米宽的横向过道。左前登机门沿用原机铰链。右前门、左后门和左右翼门跟随原机门扇先向外移，再向机尾侧滑。底层货舱门使用原版坡道开度，按侧面开口适配门板运动与碰撞。

## 协作入口

| 修改内容 | 文件 |
|---|---|
| 设计器、参数和碰撞提示 | [model.js](A380-Studio/src/model.js)、[geometry.js](A380-Studio/src/geometry.js)、[motion.js](A380-Studio/src/motion.js) |
| 快照到游戏的转换、机身、开孔及碰撞 | [bridge](APBU-A380/CabinLab/bridge) 下的 airframe、physics、gangway、interior 和 [service.mjs](APBU-A380/CabinLab/bridge/service.mjs) |
| 原机交互、舱门和楼梯定位 | [fit.lua](APBU-A380/CabinLab/src/fit.lua)、[interaction.lua](APBU-A380/CabinLab/src/interaction.lua)、[systems.lua](APBU-A380/CabinLab/src/systems.lua) |
| 机体范围、竖梯与货位坐标 | [space.hpp](APBU-A380/CabinLab/native/space.hpp)、[ladder.hpp](APBU-A380/CabinLab/native/ladder.hpp)、[cargo.hpp](APBU-A380/CabinLab/native/cargo.hpp) |
| 登机包与行李架 | [overhead.lua](APBU-A380/CabinLab/src/overhead.lua) |
| 固定格号、可用空间和网络占格编码 | [cargo.py](APBU-A380/CabinLab/bridge/cargo.py)、[fixed_cargo.hpp](APBU-A380/CabinLab/native/fixed_cargo.hpp)、[cargo_frame.asm](APBU-A380/CabinLab/native/cargo_frame.asm) |
| 货位清点、脱困、键位和主循环 | [hold.lua](APBU-A380/CabinLab/src/hold.lua)、[cabinOps.lua](APBU-A380/CabinLab/src/cabinOps.lua)、[live.lua](APBU-A380/CabinLab/src/live.lua) |
| 乘客、服务和离机 | [manifest.lua](APBU-A380/CabinLab/src/manifest.lua)、[routing.lua](APBU-A380/CabinLab/src/routing.lua)、[passengers.cpp](APBU-A380/CabinLab/native/passengers.cpp) |

从 main 建分支，一个 PR 处理一类问题。记录版本标记、复现路线、预期与实际结果，区分网页测试、脚本走位和真人操作。修改布局时尽量新增快照，保留 01 和 02 用于回归。提交前运行上文的测试并编译受影响布局。

机翼、发动机及尾翼改自 © 2026 amvlab 的 A380_nologo，已缩放、裁切、贴合及重新配色。详见 [CC BY 4.0 署名与来源](A380-Studio/reference/CREDITS.md)。项目未附带游戏本体或 UE4SS。
