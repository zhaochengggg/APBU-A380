# 胡闹航班 · A380 CabinLab

《All Passengers Buckle Up》试玩版 27472029 的单人离线实验 Mod 和网页布局设计器。开发中，建议从 02 复现问题。当前版本没有联机同步和断点续飞，退出会结束本局。

| 可编辑布局 | 版本标记 | 主舱 + 上舱 | 货位 | 楼梯 |
|---|---|---|---|---|
| [02](layouts/02.json)（默认） | cd0b935328ca | 18 + 18 | 44 地绑 + 16 矮架 | 前直梯、后旋梯、机尾横向货梯 |
| [01](layouts/01.json) | 8a4cf80552e8 | 8 + 18 | 44 地绑 + 16 矮架 | 前直梯、纵向货梯 |

两份布局保留了早期名称“折返梯 · 8 + 12 座”。实际人数由座位部件计算。这两份快照保存的是飞机布局，不含任何游戏进度。

## 先看模型或改布局

安装 Node.js 20.19+、npm 和 Python 3.11+。从仓库根目录运行以下命令，无需游戏文件。

```sh
cd A380-Studio
npm ci
npm test
npm run build
cd ..
python APBU-A380/CabinLab/bridge/launch.py --list
python APBU-A380/CabinLab/bridge/launch.py --version 02 --dest preview.local.lua
```

生成脚本只会写新文件，再次编译请换输出文件名。打开生成的 `A380-Studio/index.html`，导入 [02.json](layouts/02.json) 再编辑。网页初始样例与 02 不同。要给朋友共享修改，导出“可编辑方案 · JSON”，以新文件名放进 `layouts/`，例如 `03.json`。网页的本地保存不会自动提交到 Git。仓库版启动器只读这个目录。

## Windows 离线试玩

1. 将仓库克隆到无空格的路径。准备自己安装的干净试玩版，根目录下应有 Engine 和 TrashJet。准备 [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) 中的 `UE4SS_v4.0.0.zip`。无需解压。
2. 在根目录运行下方命令。第一条只校验游戏版本和压缩包，第二条将游戏复制到 `APBU-A380/lab` 并配置加载器。预留一份完整游戏的磁盘空间。脚本拒绝覆盖现有副本。
3. 关闭其他游戏实例，双击 [A380-Snapshot.cmd](APBU-A380/A380-Snapshot.cmd) 默认加载 02，或用 [A380-Choose.cmd](APBU-A380/A380-Choose.cmd) 选择布局。选择器使用 Python 的 Tkinter。

```powershell
python prepare.py "D:\Games\APBU-Demo" "D:\Downloads\UE4SS_v4.0.0.zip" --check
python prepare.py "D:\Games\APBU-Demo" "D:\Downloads\UE4SS_v4.0.0.zip"
```

## 玩法与待核实问题

- 接合同并给原班乘客检票，前门保持开启。F6 切换候补模式，手动模式在检票台按 F7。额外乘客沿用原合同的结算分母。
- 大件从底舱外门装载。F9 控制附近的门或机顶检修板。F4 旋转双格货，F5 捆绑或取回，钢琴占 2 × 2 格。F8 清点，登机时连按两次查漏。
- 货梯曾出现能转头、无法移动的问题。已移除暂停角色更新的逻辑。脚本测试覆盖半坡停步、持包往返、绑货和取回。**仍需真人用 WASD 验证**，尤其是斜着贴扶手、松手再走、拿货时放下和低顶跳跃。若卡住，按住移动键时按 F8，再按 Q 放手，停稳后按 F10 尝试回到安全梯口。
- F8 在本机 `APBU-A380/lab/TrashJet/Binaries/Win64/ue4ss/UE4SS.log` 写入 MOVE_CHECK，包括当时的游戏内 WASD、位置、速度和角色状态。报告问题只需摘录涉及故障的几行。不要提交完整日志、游戏本体、个人配置、存档或加载器。
- 浏览器碰撞检查是预估。设计器内的旧版游戏截面和早期货位说明仅供对照。当前机型的走位、门、乘客、随机故障和整趟结算仍需实机复查。

## 协作入口

| 修改内容 | 文件 |
|---|---|
| 设计器、参数和碰撞提示 | [model.js](A380-Studio/src/model.js)、[geometry.js](A380-Studio/src/geometry.js)、[motion.js](A380-Studio/src/motion.js) |
| 快照到游戏的转换、机身、开孔及碰撞 | [bridge](APBU-A380/CabinLab/bridge) 下的 airframe、physics、gangway、interior |
| 原机交互、舱门和楼梯定位 | [fit.lua](APBU-A380/CabinLab/src/fit.lua)、[systems.lua](APBU-A380/CabinLab/src/systems.lua) |
| 货位、脱困、键位和主循环 | [hold.lua](APBU-A380/CabinLab/src/hold.lua)、[cabinOps.lua](APBU-A380/CabinLab/src/cabinOps.lua)、[live.lua](APBU-A380/CabinLab/src/live.lua) |
| 乘客、服务和离机 | [manifest.lua](APBU-A380/CabinLab/src/manifest.lua)、[orders.lua](APBU-A380/CabinLab/src/orders.lua)、[exit.lua](APBU-A380/CabinLab/src/exit.lua) |

从 main 建分支，一个 PR 处理一类问题。记录版本标记、复现路线、预期与实际结果，区分网页测试、脚本走位和真人操作。修改布局时尽量新增快照，保留 01 和 02 用于回归。提交前运行上文的测试并编译受影响布局。

机翼、发动机及尾翼改自 © 2026 amvlab 的 A380_nologo，已缩放、裁切、贴合及重新配色。详见 [CC BY 4.0 署名与来源](A380-Studio/reference/CREDITS.md)。项目未附带游戏本体或 UE4SS。