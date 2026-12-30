# 参考模型与授权

© 2026 amvlab。参考文件 [A380_nologo.glb](https://github.com/amvlab/aircraft-models/blob/main/models/A380_nologo.glb) 来自 [amvlab/aircraft-models](https://github.com/amvlab/aircraft-models)，按 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 使用。原授权说明见 [LICENSE](LICENSE)。

- 参考模型的离线副本位于本目录。脚本 `tools/reference.py` 核对源文件校验值，提取三角面、分组、裁切翼根，并输出 `src/amv.json`。
- “原型”保留参考机体比例，等比缩放到当前设计长度并重新配色。原始贴图未用于预览。
- 设计模式使用独立定义的参数化机身、楼板与客舱，在参考模型基础上调整机翼、发动机和尾翼的位置、尺寸、形状与涂装。平面图和侧视图使用相关网格的投影。
- 发布截图、图纸或导出的模型时，请保留作者、来源链接、许可和修改说明。示例署名为“机翼、发动机及尾翼改自 amvlab 的 A380_nologo，已缩放、裁切和重新配色，CC BY 4.0”，并附上方来源与许可链接。

网页内嵌 Three.js、Lucide、polygon-clipping 及其运行依赖。打开右下角信息按钮，在“许可与署名”里查看完整声明。
