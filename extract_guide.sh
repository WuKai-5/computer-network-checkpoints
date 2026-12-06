#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计" || exit 1
python3 - <<'PY'
import zipfile, re, glob
f = glob.glob("计算机网络课程设计实验指导书*.docx")[0]
print("文件:", f)
xml = zipfile.ZipFile(f).read("word/document.xml").decode("utf-8", "ignore")
xml = xml.replace("</w:p>", "\n")
text = re.sub(r"<[^>]+>", "", xml)
lines = [l.strip() for l in text.split("\n") if l.strip()]
open("/tmp/guide.txt","w").write("\n".join(lines))
print("总行数:", len(lines))
# 找实验五相关
idx = [i for i,l in enumerate(lines) if "实验五" in l or "实验 5" in l or "真实网络" in l]
print("命中行号:", idx[:20])
for i in idx[:3]:
    print("---- 上下文 ----")
    print("\n".join(lines[max(0,i-2):i+40]))
PY
