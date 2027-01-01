# 货舱隔离回归

面向 Windows 试玩版 27809580，须使用可信的本地构建。请用单独的测试目录，禁止指向正式安装、个人存档或正常游玩的 A380 副本。测试调用原生装卸，不自动操作系统键鼠。按检查项布置角色和物品，读取游戏选中的格号、原物引用、占格、转向、绑带组件位置和包围盒。不验证按键绑定、音效或渲染画面。下表区分脚本布置的装卸检查与实飞结算。

准备 Python 3.11 以上、psutil、两个与游戏安装独立的完整副本和 UE4SS v4。目录参数下需有 logs、host 和 guest。两个角色目录各含独立的 queue-profile 目录和 lab/TrashJet/Binaries/Win64。Win64 下预置 CabinLabCrew.dll、dwmapi.dll、ue4ss/UE4SS.dll、ue4ss/UE4SS.log、ue4ss/Mods/DeckProbe/Scripts/main.lua，ue4ss/Mods/mods.txt 只写一行 DeckProbe : 0。各文件不得为硬链接或重解析点。运行前检查副本空闲、路径及游戏和加载器散列，临时换入当前构建，退出后恢复四个工作文件。测试使用独立用户目录，禁用 Steam 和声音，仅连接本机。不要强行中断恢复过程。

在仓库根目录运行，使用新标签保留之前的日志。第二个位置参数是标签，第三个是本地编译的压缩包。

```powershell
python -B tests/cargo/check.py $QaRoot capacity07 out/A380-Classic-07-R19-27809580.zip capacity
python -B tests/cargo/check.py $QaRoot late07 out/A380-Classic-07-R19-27809580.zip late
python -B tests/cargo/check.py $QaRoot aircase07 out/A380-Classic-07-R19-27809580.zip aircase
python -B tests/cargo/check.py $QaRoot rails07 out/A380-Classic-07-R19-27809580.zip rails
python -B tests/cargo/check.py $QaRoot bank07 out/A380-Classic-07-R19-27809580.zip bank
python -B tests/cargo/check.py $QaRoot flight07 out/A380-Classic-07-R19-27809580.zip flight
python -B tests/cargo/check.py $QaRoot grid06 out/A380-Classic-06-R19-27809580.zip capacity
python -B tests/cargo/check.py $QaRoot late06 out/A380-Classic-06-R19-27809580.zip late
python -B tests/cargo/check.py $QaRoot trial1 out/A380-Classic-05-R19-27809580.zip all
python -B tests/cargo/check.py $QaRoot trial2 out/A380-Classic-05-R19-27809580.zip spills
python -B tests/cargo/check.py $QaRoot trial3 out/A380-Classic-05-R19-27809580.zip events
python -B tests/cargo/check.py $QaRoot trial4 out/A380-Classic-05-R19-27809580.zip layers
python -B tests/cargo/check.py $QaRoot final1 out/A380-Classic-05-R19-27809580.zip flight
python -B tests/cargo/check.py $QaRoot alps1 out/A380-Classic-05-R19-27809580.zip basin
python -B tests/cargo/check.py $QaRoot gust1 out/A380-Classic-05-R19-27809580.zip gust
python -B tests/cargo/check.py $QaRoot gate1 out/A380-Classic-05-R19-27809580.zip boarding
python -B tests/cargo/check.py $QaRoot awake1 out/A380-Awakening-05-R19-27809580.zip awake
python -B tests/cargo/check.py $QaRoot eco1 out/A380-Awakening-05-R19-27809580.zip ecosystem
```

| 末尾参数 | 复查内容 |
| --- | --- |
| delivery | 07 普通版首日，使用中文、空白测试档。真实检票并托运 9 件，客机取满箱走坡道，房主单绑第 9 件。脚本驾驶起降，读取两端结算明细和转天清场。随机航班、天气、故障均可能影响结果 |
| aircase | 07 脚本放置九件托运物，验证拒收第九件、原生准星固定四格、另一端同步、逐件卸空、两节车斗和拾取被拒。此项不核对结算 |
| rails | 07 客机上舱机顶梯和房主外侧机翼梯，读原提示，调用交互并给移动轴输入，检查中途高度、开盖及上下端点 |
| bank | 真实检票后设置巡航开局，关闭舱门、不贴胶带，原生驾驶输入交替机动。检查离座、回到原层原座及是否判负 |
| boarding | 第一天由队友在柜台瞄准并模拟 E 开启和停止，房主手动接下一本护照。队友重新开启后两人离开柜台，核对两端计数、9 个不同座号和自动复位。无图形模式不验实体键盘和画面 |
| gust | 02 在空中布置固定乱流强度，提前首次阵风和气穴，比较原生逐帧姿态、下坠量、过载与两端镜头消息 |
| flight | 副驾键盘预选高度、跨项滚一格速度并回传、手飞正打与反打、自动驾驶转向、原生 AUTO 在 1 公里外重接和圈内断开与拒绝接通、雪山短跑道前 770 米直线进近。比较房主和队友的原生飞行状态与 R16.3 仪表采样，包括 AP、轮、襟翼、跑道偏移和着陆报告。无图形模式不验画面 |
| basin | 同一组转向检查，改从跑道前 4.8 公里开始，通过原生驾驶输入盘旋下降两圈并接地 |
| all | 两端同时装货、动画未完成时转头、跨列自行车和钢琴、同格竞争 |
| parallel | 远端同时绑货，取下再绑 |
| rotate | 两边被占后原版自动转向 |
| edge | 钢琴占最后四格，检查超过 32767 的编号 |
| late | 晚加入、两个身份字段相同的箱子，取下再绑 |
| layers | 02 巡航布置。原生抽取进水，比较两层乘客的惊吓计时。测试火点用实际灭火器隔层和同层喷射，队友观察火势。主舱水渍先从货舱跑过，再从主舱跑过，检查原版摔倒冷却及掉工具。限制两名旅客的加速度并推进卡住计时，检查原生复位、楼层和坐回指定座位。请勿把测试脚本放进玩家包。 |
| events | 先用登机用例让 9 名旅客入座，记录架上旧行李的位置和身份，再检查独立进水、火点、原生顶柜掉包、烟雾和两端同步。蔓延受随机条件影响，用例会检查所有已发生的蔓延是否同层，输出实际火点数。仅有一个火点时不能证明蔓延成功。详见[事件排查](../../docs/event-audit.md) |
| spills | 复用同一双进程环境，检查原生溢水、扩散、两个客舱的呕吐物、拖把清理计数和两端同步。另见[测试条件](../../docs/native-review.md) |
| awake | 05 异星版。首日航线 82373 布置空中起点，直飞进入活星口腔，核对两端原生坠机原因及扣款 |
| ecosystem | 05 异星版。航线 82381，核对两端吞星、活星消失、巨手合拢、抓取目标，以及房主唯一触发和同一份原生坠机结算 |
| capacity | 单独启动房主，暂停机舱业务更新，逐格绑货并核对 60、88 或 92 件物品和绑带 |

可单独使用 bike、piano 或 race 排查失败步骤。对应测试用 Lua 仅在测试副本临时加载，不能随玩家包分发。测试结果和游戏文件不要提交。
