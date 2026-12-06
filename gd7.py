import re, zipfile

DOCX = "/mnt/d/.a学习/计算机网络实验报告/课程设计/计算机网络课程设计实验指导书 (1).docx"
xml = zipfile.ZipFile(DOCX).read("word/document.xml").decode("utf-8")
t = re.sub(r"<[^>]+>", "", xml)
t = re.sub(r"\s+", " ", t)

print("总字数约:", len(t))
for kw in ["check7", "Checkpoint 7", "第七", "endtoend", "tcp_eth_udp", "fun_router"]:
    hits = [m.start() for m in re.finditer(kw, t)]
    print(f"\n### 关键字 {kw}：{len(hits)} 处")
    for s in hits[:4]:
        print("   ...", t[max(0, s - 150):s + 250].strip()[:380])
