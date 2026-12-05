#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""解析 ping -D -n -i 0.2 的输出，计算 check4 要求的统计量并出图。"""
import argparse
import re
import json
import datetime as dt

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager

for f in ["Noto Sans CJK JP", "Noto Sans CJK SC", "Noto Serif CJK JP"]:
    if any(f in x.name for x in font_manager.fontManager.ttflist):
        plt.rcParams["font.family"] = f
        plt.rcParams["font.sans-serif"] = [f]
        break
plt.rcParams["axes.unicode_minus"] = False

LINE = re.compile(r"^\[(\d+\.\d+)\]\s+\d+ bytes from .*icmp_seq=(\d+).*time[=<](\d+\.?\d*) ms")


def parse(path):
    ts, seq, rtt = [], [], []
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            m = LINE.match(line.strip())
            if m:
                ts.append(float(m.group(1)))
                seq.append(int(m.group(2)))
                rtt.append(float(m.group(3)))
    return np.array(ts), np.array(seq), np.array(rtt)


def longest_run(flags, value):
    best = cur = 0
    for f in flags:
        if f == value:
            cur += 1
            best = max(best, cur)
        else:
            cur = 0
    return best


def analyze(path, host, prefix, sent=None):
    ts, seq, rtt = parse(path)
    if len(seq) == 0:
        raise ValueError("没有解析到任何回包，请检查 ping 的 -D 输出")

    highest = int(seq.max())
    if sent is None:
        text = open(path, encoding="utf-8", errors="replace").read()
        received_summary = re.search(r"(?m)^\s*(\d+) packets transmitted", text)
        sent = int(received_summary[1]) if received_summary else highest
        if not received_summary:
            print("缺少发送汇总，按最大应答序号估算，末尾丢包无法计入。")
    if sent < highest:
        raise ValueError("发送数不能小于日志中的最大应答序号")
    n = sent
    got = np.zeros(n + 1, dtype=bool)          # got[i] = 第 i 个请求是否有回包
    rtt_of = np.full(n + 1, np.nan)
    time_of = np.full(n + 1, np.nan)
    for s, t, r in zip(seq, ts, rtt):
        if s <= n and not got[s]:
            got[s] = True
            rtt_of[s] = r
            time_of[s] = t

    reqs = got[1:]
    sent = n
    recv = int(reqs.sum())

    # 5. 丢包/成功的自相关（条件概率），k = -10..10
    span_k = min(10, n - 1)
    ks = list(range(-span_k, span_k + 1))
    p_succ, p_loss, cnt_succ, cnt_loss = [], [], [], []
    for k in ks:
        if k >= 0:
            base = np.arange(1, n - k + 1)
            tgt = base + k
        else:
            base = np.arange(1 - k, n + 1)
            tgt = base + k
        b_ok = got[base]
        b_bad = ~b_ok
        cnt_succ.append(int(b_ok.sum()))
        cnt_loss.append(int(b_bad.sum()))
        p_succ.append(float(got[tgt][b_ok].mean()) if b_ok.sum() else np.nan)
        p_loss.append(float((~got[tgt])[b_bad].mean()) if b_bad.sum() else np.nan)

    # 10. RTT(N) 与 RTT(N+1) 的相关
    pair_ok = got[1:n] & got[2:n + 1]
    x_rtt = rtt_of[1:n][pair_ok]
    y_rtt = rtt_of[2:n + 1][pair_ok]
    corr = (float(np.corrcoef(x_rtt, y_rtt)[0, 1])
            if len(x_rtt) > 2 and x_rtt.std() > 0 and y_rtt.std() > 0 else None)

    valid_rtt = rtt_of[1:][~np.isnan(rtt_of[1:])]
    valid_t = time_of[1:][~np.isnan(time_of[1:])]
    t_start = dt.datetime.fromtimestamp(valid_t[0])
    t_end = dt.datetime.fromtimestamp(valid_t[-1])
    span = valid_t[-1] - valid_t[0]

    stats = {
        "host": host,
        "文件": path,
        "请求数": sent,
        "回包数": recv,
        "整段到达率": round(recv / sent, 4) if sent else None,
        "观测时长_s": round(float(span), 1),
        "起止": f"{t_start:%Y-%m-%d %H:%M:%S} ~ {t_end:%H:%M:%S}",
        "最长连续成功": longest_run(reqs, True),
        "最长连续丢包": longest_run(reqs, False),
        "最小RTT_ms": round(float(valid_rtt.min()), 2),
        "最大RTT_ms": round(float(valid_rtt.max()), 2),
        "平均RTT_ms": round(float(valid_rtt.mean()), 2),
        "RTT中位数_ms": round(float(np.median(valid_rtt)), 2),
        "RTT标准差_ms": round(float(valid_rtt.std()), 2),
        "相邻RTT相关系数": round(corr, 4) if corr is not None else None,
        "自相关_k_m1_成功": round(p_succ[ks.index(-1)], 4) if -1 in ks and np.isfinite(p_succ[ks.index(-1)]) else None,
        "自相关_k_p1_丢包": round(p_loss[ks.index(1)], 4) if 1 in ks and np.isfinite(p_loss[ks.index(1)]) else None,
    }

    # 图 1：RTT 随时间
    tvals = np.array([dt.datetime.fromtimestamp(t) for t in valid_t])
    fig, ax = plt.subplots(figsize=(11, 4.2))
    ax.plot(tvals, valid_rtt, lw=0.7, color="#1f77b4")
    ax.set_xlabel("时间")
    ax.set_ylabel("RTT (ms)")
    ax.set_title(f"RTT 随时间变化 — {host}")
    ax.grid(alpha=0.3)
    fig.autofmt_xdate()
    fig.tight_layout()
    fig.savefig(f"{prefix}_rtt_time.png", dpi=150)
    plt.close(fig)

    # 图 2：RTT 的 CDF
    fig, ax = plt.subplots(figsize=(6.5, 4.3))
    xs = np.sort(valid_rtt)
    ys = np.arange(1, len(xs) + 1) / len(xs)
    ax.plot(xs, ys, color="#d62728")
    ax.set_xlabel("RTT (ms)")
    ax.set_ylabel("累计比例 P(RTT <= x)")
    ax.set_title(f"RTT 经验分布函数（CDF）— {host}")
    ax.grid(alpha=0.3)
    fig.tight_layout()
    fig.savefig(f"{prefix}_cdf.png", dpi=150)
    plt.close(fig)

    # 图 3：RTT(N) vs RTT(N+1)
    fig, ax = plt.subplots(figsize=(6, 5))
    ax.scatter(x_rtt, y_rtt, s=4, alpha=0.45, color="#2ca02c")
    ax.set_xlabel("第 N 个 ping 的 RTT (ms)")
    ax.set_ylabel("第 N+1 个 ping 的 RTT (ms)")
    r_label = f"{corr:.3f}" if corr is not None else "无可用相关系数"
    ax.set_title(f"相邻 RTT 散点（r = {r_label}）— {host}")
    ax.grid(alpha=0.3)
    fig.tight_layout()
    fig.savefig(f"{prefix}_scatter.png", dpi=150)
    plt.close(fig)

    # 图 4：丢包自相关
    fig, ax = plt.subplots(figsize=(8.5, 4.3))
    w = 0.4
    ax.bar([k - w / 2 for k in ks], p_succ, width=w, label="前提：第 N 个成功 → 第 N+k 也成功", color="#1f77b4")
    ax.bar([k + w / 2 for k in ks], p_loss, width=w, label="前提：第 N 个丢失 → 第 N+k 也丢失", color="#d62728")
    ax.axhline(recv / sent, ls="--", lw=1, color="gray", label=f"整体到达率 {recv/sent:.2f}")
    ax.set_xticks(ks)
    ax.set_xlabel("k（间隔多少个 ping）")
    ax.set_ylabel("条件概率")
    ax.set_title(f"丢包/成功的时间自相关 — {host}")
    ax.legend(fontsize=7, loc="best")
    ax.grid(alpha=0.3, axis="y")
    fig.tight_layout()
    fig.savefig(f"{prefix}_autocorr.png", dpi=150)
    plt.close(fig)

    with open(f"{prefix}_stats.json", "w", encoding="utf-8") as fh:
        json.dump({**stats, "自相关": {"k": ks, "P成功|成功": [round(p, 4) if p == p else None for p in p_succ],
                                      "P丢包|丢包": [round(p, 4) if p == p else None for p in p_loss]}},
                  fh, ensure_ascii=False, indent=2)
    for k, v in stats.items():
        print(f"{k}: {v}")
    return stats


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path")
    parser.add_argument("host")
    parser.add_argument("prefix")
    parser.add_argument("--sent", type=int, help="日志无汇总时的实际请求总数")
    args = parser.parse_args()
    try:
        analyze(args.path, args.host, args.prefix, args.sent)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")
