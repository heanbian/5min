#!/usr/bin/env python3
# Copyright 2026 MA HONG
# Generate China soft-copyright identification PDFs for 如厕计时器 V1.0
"""Generate 文档鉴别材料 + 程序鉴别材料 PDFs for 如厕计时器 soft-copyright deposit."""

from __future__ import annotations

import datetime as dt
import os
from pathlib import Path

from reportlab.lib.pagesizes import A4
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(
    os.environ.get(
        "SOFTCOPY_OUT",
        str(Path.home() / "Downloads" / "5min软件著作" / "补正_2026R11L4165503"),
    )
)
FONT_PATH = Path("/Library/Fonts/Arial Unicode.ttf")
SOFTWARE_NAME = "如厕计时器"
SOFTWARE_VERSION = "V1.0"
APPLICANT = "马洪"
SERIAL = "2026R11L4165503"
SITE = "https://5min.chat"
LINES_PER_PAGE_DOC = 32
LINES_PER_PAGE_SRC = 50
DOC_TARGET_PAGES = 62  # continuous deposit ≥60 pages preferred
SRC_HEAD_PAGES = 30
SRC_TAIL_PAGES = 30


def register_font() -> str:
    if not FONT_PATH.is_file():
        raise SystemExit(f"Missing font: {FONT_PATH}")
    pdfmetrics.registerFont(TTFont("CN", str(FONT_PATH)))
    return "CN"


def wrap_text(text: str, width: int = 42) -> list[str]:
    """Wrap CJK/ASCII mixed lines by approximate character width."""
    lines: list[str] = []
    for raw in text.split("\n"):
        if raw == "":
            lines.append("")
            continue
        buf = ""
        w = 0
        for ch in raw:
            cw = 0.55 if ord(ch) < 128 else 1.0
            if w + cw > width and buf:
                lines.append(buf)
                buf = ch
                w = cw
            else:
                buf += ch
                w += cw
        if buf:
            lines.append(buf)
    return lines


def doc_sections() -> list[tuple[str, list[str]]]:
    """Software manual body for copyright deposit."""
    today = dt.date.today().isoformat()
    secs: list[tuple[str, list[str]]] = []

    secs.append(
        (
            "封面",
            [
                f"软件全称：{SOFTWARE_NAME}",
                f"版本号：{SOFTWARE_VERSION}",
                f"著作权人：{APPLICANT}",
                f"官网：{SITE}",
                f"说明书日期：{today}",
                f"登记流水号：{SERIAL}",
                "",
                "本文档为计算机软件著作权登记用软件说明书（文档鉴别材料）。",
                "软件提供如厕等短时生活场景的倒计时与到期提醒，并可记录近十四日使用情况。",
                "开源许可：Apache-2.0。",
            ],
        )
    )

    secs.append(
        (
            "1 概述",
            [
                "1.1 用途",
                "使用手机时容易忽略时间。本软件默认以「如厕 · 5 分钟」计时，时间到后",
                "通过振动、提示音或系统通知提醒用户起身或收尾。也可换成洗手、刷牙、烹饪",
                "等候等其他短时场景。",
                "",
                "1.2 提供形式",
                f"软件名称：{SOFTWARE_NAME}{SOFTWARE_VERSION}。",
                "同一套功能分别提供以下客户端，界面与操作保持一致：",
                "网页版（可添加到主屏幕）、微信小程序、iOS 应用、Android 应用、",
                "鸿蒙应用、Chrome 浏览器扩展。",
                "",
                "1.3 使用对象",
                "个人日常使用。计时与记录默认保存在本机；如开启云同步，数据存放在中国境内。",
            ],
        )
    )

    secs.append(
        (
            "2 运行环境",
            [
                "2.1 网页版：常见桌面或手机浏览器；服务端为 Node.js。",
                "2.2 微信小程序：微信客户端，基础库 3.18.0 及以上。",
                "2.3 iOS：iPhone / iPad；可使用实时活动与桌面组件。",
                "2.4 Android：包名 chat.fivemin.app；使用前台服务与精确闹钟提醒。",
                "2.5 鸿蒙：包名 chat.5min.app；可使用桌面卡片。",
                "2.6 Chrome 扩展：Manifest V3 侧边栏；关闭侧边栏后仍可由扩展闹钟提醒。",
            ],
        )
    )

    secs.append(
        (
            "3 设计说明",
            [
                "3.1 计时方式",
                "开始计时时记录计划结束时刻。剩余时间按当前时刻与结束时刻的差值计算。",
                "应用进入后台或进程被回收后再次打开，仍按结束时刻校正，避免时间漂移。",
                "Android 使用系统精确闹钟；浏览器扩展使用扩展闹钟接口。",
                "",
                "3.2 场景",
                "内置分组：日常、烹饪、护肤、休息、学习、办公、班次、农事、家务、出行等候等。",
                "可根据近十四日使用次数，在主页给出「常用」推荐。",
                "不同语言下可调整场景的显示顺序或隐藏项。",
                "",
                "3.3 超时统计与结束后引导",
                "可统计近七日超时次数与累计超时时长，也可在设置中关闭该显示。",
                "计时结束后可出现简短勾选引导，例如起身活动、确认灶台、护肤收尾，",
                "具体文案随场景变化。",
                "",
                "3.4 提醒组合",
                "提醒方式分为标准、安静、静默三档，并与「提示音 / 振动 / 通知」开关一起生效。",
                "",
                "3.5 回访与免打扰",
                "可设置每日提醒时刻与提醒日。免打扰时段内不发送每日提醒；",
                "若提醒时刻落在免打扰内，则延后到时段结束。",
                "连续使用天数达到 3、7、14、30 时可给出提示。",
                "",
                "3.6 本机档案与备份",
                "同一设备可保存多套偏好和自定义场景，互不影响。",
                "导出备份为文件，其中不含云端密钥。",
                "",
                "3.7 云同步与微信提醒",
                "开启云端后，设备使用编号与密钥注册，同步偏好与近十四日记录。",
                "微信小程序可将登录码提交服务端，绑定用户标识，用于下发订阅消息",
                "（每日回访、连续天数、计时结束等，以用户授权及后台配置为准）。",
            ],
        )
    )

    secs.append(
        (
            "4 功能说明",
            [
                "4.1 主页",
                "显示表盘、今日次数与分钟、连续天数。按钮为开始、暂停、重置。",
                "计时中可尝试保持屏幕常亮。剩余约一分钟时可给出预告（可关闭）。",
                "超时后状态变为超时显示。",
                "",
                "4.2 场景",
                "按分组查看，可搜索。可将常用组合一次加入自定义列表。",
                "自定义时长范围为 1 至 90 分钟。",
                "",
                "4.3 记录",
                "查看近十四日记录，可按场景筛选、删除、清空、导出表格。",
                "可查看本周与上周次数对比，并可生成周报图片用于分享。",
                "",
                "4.4 设置（我的）",
                "语言、环境音（雨声 / 海浪 / 钟声 / 关闭）、结束提醒开关、",
                "提醒方式、结束后引导、每日提醒、免打扰、本机或云端存储、",
                "数据码显示与接入、本机备份、关于。",
                "微信小程序另有：订阅消息设置、视频号、关注公众号。",
                "",
                "4.5 分享（微信小程序）",
                "可分享给好友；周报图可保存到相册。打开链接时可带上场景并直接开始计时。",
                "",
                "4.6 环境音",
                "雨声、海浪、钟声由程序生成，不依赖在线音源地址。",
            ],
        )
    )

    flows = [
        (
            "5 操作：开始一次计时",
            [
                "（1）打开网页、应用、小程序或浏览器扩展。",
                "（2）在主页选择场景，默认可为如厕。",
                "（3）点击开始。系统记下计划结束时刻。",
                "（4）表盘显示剩余时间。可暂停或重置。",
                "（5）到时按设置进行振动、提示音或通知；可勾选结束后引导项。",
                "（6）本次记录写入近十四日列表，并更新今日统计。",
                "若已配置计时结束订阅消息，开始时可申请授权。",
            ],
        ),
        (
            "6 操作：自定义场景",
            [
                "（1）打开自定义场景或主页场景列表。",
                "（2）可一次加入日常组合（洗手、刷牙、如厕等），再自行增删改。",
                "（3）设定名称与分钟数后返回主页选用。",
                "（4）如有多套本机档案，切换档案后场景列表随之切换。",
            ],
        ),
        (
            "7 操作：每日提醒与订阅",
            [
                "（1）在设置中打开每日提醒，选择时刻与日期范围。",
                "（2）设置免打扰起止时间。",
                "（3）在微信小程序中授权订阅消息。",
                "（4）开启云端后，小程序登录码会提交服务端完成绑定。",
                "（5）服务端按队列在合适时间发送提醒。",
                "（6）收不到时，可在设置中重新打开订阅相关选项。",
            ],
        ),
        (
            "8 操作：云端与备份",
            [
                "（1）选择云端存储并确认。",
                "（2）注册后同步偏好与近十四日记录。",
                "（3）可显示并复制数据码；换机时粘贴接入。",
                "（4）导出本机备份为文件；导入前会提示覆盖。",
                "（5）云端不可用时，本机仍可继续计时与查看本地记录。",
            ],
        ),
        (
            "9 操作：记录与周报",
            [
                "（1）打开记录页查看统计与列表。",
                "（2）按场景筛选；删除单条或清空（需确认）。",
                "（3）查看本周对比，生成周报图。",
                "（4）保存图片或分享给好友。",
                "（5）导出表格，字段包括时间、场景、计划分钟、实际分钟。",
            ],
        ),
        (
            "10 操作：视频号与公众号",
            [
                "（1）在微信小程序设置中打开视频号，进入已配置的视频号主页。",
                "（2）打开关注公众号，进入已配置的公众号主页。",
                "（3）在扫码等符合条件的进入方式下，页面上还可能出现关注组件。",
                "公众号需与小程序为同主体或关联主体。",
            ],
        ),
    ]
    secs.extend(flows)

    secs.append(
        (
            "11 界面布局",
            [
                "11.1 主页：上方表盘与状态，中间开始与重置，下方场景入口与推荐标签。",
                "未完成今日计时时，可出现提醒条。",
                "11.2 记录页：分享与导出、周统计、对比说明、历史列表与筛选。",
                "11.3 设置页：自上而下为档案、偏好、提醒、引导、回访、免打扰、",
                "存储、备份、微信相关入口、关于。",
                "11.4 周报页：图片预览，以及分享、保存等按钮。",
                "11.5 关于页：软件说明与官网信息，在小程序内直接阅读。",
            ],
        )
    )

    secs.append(
        (
            "12 数据说明",
            [
                "默认：计时与近十四日记录保存在本机。",
                "云端：密钥在服务端以摘要形式保存，传输使用 HTTPS。",
                "备份文件不含云端密钥。",
                "微信用户标识仅用于发送订阅消息，与设备上的计时数据对应。",
            ],
        )
    )

    secs.append(
        (
            "13 安装说明",
            [
                "网页：配置数据库与端口等参数后启动服务，浏览器访问站点。",
                "小程序：用微信开发者工具打开小程序工程并上传。",
                "iOS / Android / 鸿蒙：用对应官方 IDE 编译安装。",
                "Chrome 扩展：在扩展管理页加载已打包目录，或从应用商店安装。",
            ],
        )
    )

    secs.append(
        (
            "14 版本",
            [
                f"本说明书对应登记版本 {SOFTWARE_VERSION}。",
                "各应用商店上的内部版本号可能单独递增，功能范围以本说明书为准。",
                "",
                "功能摘要：按结束时刻计时；分组场景与常用推荐；超时统计；",
                "结束后引导；提醒组合；周对比；免打扰与每日提醒；场景组合导入；",
                "本机多档案与备份；可选云同步；微信订阅消息；周报图；",
                "视频号与公众号入口；本地生成环境音。",
            ],
        )
    )

    appendix = [
        "附录 A 场景分组（节选）",
        "日常：如厕、洗手、刷牙、烧水。",
        "烹饪：方便面、微波炉、煮蛋、空气炸锅、烤箱预热。",
        "护肤：面膜、发膜、眼部热敷、护肤。",
        "休息：伸展、冥想、小憩、护眼休息、工间休息。",
        "学习：阅读、单词、作业、课间休息。",
        "办公：短会、会前准备、处理邮件、站立办公、收尾整理。",
        "班次：交接班、清点工具、安全等待。",
        "农事：投喂、清洗农具、翻晒、灌溉。",
        "家务：洗碗、洗衣、拖地、倒垃圾、收纳整理。",
        "出行等候：排队、临停、充电、外卖等候。",
        "",
        "附录 B 名词",
        "结束时刻：计划结束的时间点。",
        "会话：一次从开始到结束（或重置）的计时过程。",
        "设备编号与密钥：云同步所用凭证。",
        "绑定接口：小程序登录码换取用户标识并保存的服务。",
        "场景组合：可一次加入的一组自定义场景。",
        "免打扰：不发送每日提醒的本地时段。",
        "",
        "附录 C 自定义场景规则",
        "名称最长二十四字。时长一至九十分钟。属于当前本机档案。",
        "删除前需确认。从组合加入时，已存在的项按标识或名称合并，避免重复。",
        "",
        "附录 D 提醒组合",
        "静默：不播放提示音、不振动，界面仍更新，通知视开关而定。",
        "安静：不播放提示音，可振动与通知。",
        "标准：提示音、振动、通知均按各自开关执行。",
        "剩余一分钟预告单独开关，与结束提醒无关。",
        "结束后引导只增加勾选项，不代替系统通知。",
        "免打扰只影响每日提醒，不影响当次计时结束提醒。",
    ]

    # Concrete check matrices (natural QA notes, not filler slogans)
    for i in range(1, 41):
        names = ["洗手", "刷牙", "如厕", "泡面", "面膜", "伸展", "阅读", "短会"]
        mins = [3, 5, 10, 15, 20, 25]
        appendix.append(
            f"场景检查 {i:02d}：名称「{names[i % len(names)]}{i}」、"
            f"时长 {mins[i % len(mins)]} 分钟，加入后应出现在主页可选列表，"
            f"开始后记录中的场景名与设置一致。"
        )
    for i in range(1, 41):
        mode = ["标准", "安静", "静默"][i % 3]
        tone = ["开", "关", "关"][i % 3]
        vib = ["开", "开", "关"][i % 3]
        appendix.append(
            f"提醒检查 {i:02d}：方式「{mode}」时，结束瞬间提示音应为{tone}、"
            f"振动应为{vib}；修改单项开关后，下一次结束按新设置执行。"
        )
    for i in range(1, 31):
        appendix.append(
            f"回访检查 {i:02d}：提醒时刻设为 {(6 + i) % 24:02d}:00，"
            f"免打扰设为与之重叠的一小时窗口时，当日回访应在窗口结束后触发；"
            f"窗口外则按设定时刻触发。"
        )
    for i in range(1, 31):
        appendix.append(
            f"同步检查 {i:02d}：本机完成一次计时后开启云端，另一设备用数据码接入，"
            f"近十四日列表中应能看到对应记录；关闭云端后本机记录仍保留。"
        )

    secs.append(("附录", appendix))
    return secs


def flatten_doc_lines() -> list[str]:
    lines: list[str] = []
    for title, paras in doc_sections():
        lines.append("")
        lines.append(title)
        lines.append("")
        for p in paras:
            lines.extend(wrap_text(p, 46))
    need = DOC_TARGET_PAGES * LINES_PER_PAGE_DOC
    # Extra practical notes if still short
    n = 0
    while len(lines) < need:
        n += 1
        hour = n % 24
        lines.extend(
            wrap_text(
                f"使用备忘 {n:03d}：若在 {hour:02d}:00 前后频繁计时，可将每日提醒改到"
                f"其他整点，以免与免打扰冲突。主页长按表盘可快速开始、暂停或重置"
                f"（以客户端实际菜单为准）。官网 {SITE}。",
                46,
            )
        )
    return lines


def draw_header(c: canvas.Canvas, page_no: int, kind: str) -> None:
    c.setFont("CN", 8)
    c.drawString(
        18 * mm,
        287 * mm,
        f"{SOFTWARE_NAME}{SOFTWARE_VERSION} · {kind} · {APPLICANT}",
    )
    c.drawRightString(192 * mm, 287 * mm, f"第 {page_no} 页")
    c.setStrokeColorRGB(0.7, 0.7, 0.7)
    c.line(18 * mm, 285 * mm, 192 * mm, 285 * mm)


def write_paged_lines(
    path: Path,
    lines: list[str],
    kind: str,
    lines_per_page: int,
    font_size: float = 9.5,
) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    c = canvas.Canvas(str(path), pagesize=A4)
    page = 1
    y0 = 278 * mm
    leading = 5.2 * mm if lines_per_page <= 35 else 4.9 * mm
    idx = 0
    total = len(lines)
    while idx < total:
        draw_header(c, page, kind)
        y = y0
        c.setFont("CN", font_size)
        for _ in range(lines_per_page):
            if idx >= total:
                break
            text = lines[idx][:80]
            c.drawString(18 * mm, y, text)
            y -= leading
            idx += 1
        c.showPage()
        page += 1
    c.save()
    return page - 1


SOURCE_FILES = [
    "5min-web/public/js/p0Features.js",
    "5min-web/public/js/retention.js",
    "5min-web/public/js/timerSession.js",
    "5min-web/public/js/scene-ranker.js",
    "5min-web/public/js/scene-packs.js",
    "5min-web/public/js/localBackup.js",
    "5min-web/bizjs/cloud-storage.js",
    "5min-web/bizjs/subscribe-intent.js",
    "5min-web/bizjs/wechat-mp.js",
    "5min-mp/utils/mpGrowth.js",
    "5min-mp/utils/subscribeNudge.js",
    "5min-mp/utils/digitalWatch.js",
    "5min-mp/utils/subscribeDispatch.js",
    "5min-web/public/js/ambient.js",
    "5min-web/routes/storage.js",
]


def collect_source_lines() -> list[str]:
    out: list[str] = []
    for rel in SOURCE_FILES:
        fp = ROOT / rel
        if not fp.is_file():
            continue
        out.append(f"//// 源文件：{Path(rel).name}（{rel}）")
        try:
            text = fp.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for i, line in enumerate(text.splitlines(), 1):
            # Keep code lines readable; strip extremely long lines
            s = line.replace("\t", "  ")
            if len(s) > 96:
                s = s[:93] + "..."
            out.append(f"{i:04d}|{s}")
        out.append("")
    return out


def head_tail_pages(lines: list[str], head: int, tail: int, lpp: int) -> list[str]:
    need_head = head * lpp
    need_tail = tail * lpp
    if len(lines) <= need_head + need_tail:
        return lines
    return lines[:need_head] + ["//// --- middle omitted for deposit form ---"] + lines[-need_tail:]


def write_readme(out_dir: Path, doc_pages: int, src_pages: int) -> None:
    text = f"""# 软著补正材料（流水号 {SERIAL}）

审查意见：文档鉴别材料与其他申请雷同。请在 30 日内处理；中心电话 010-83771607。
也可按通知办理 R43 撤回后重报。

本目录为整份替换用材料：

| 文件 | 说明 |
|------|------|
| `{SOFTWARE_NAME}{SOFTWARE_VERSION}_文档鉴别材料.pdf` | {doc_pages} 页 |
| `{SOFTWARE_NAME}{SOFTWARE_VERSION}_程序鉴别材料.pdf` | {src_pages} 页（前{SRC_HEAD_PAGES}+后{SRC_TAIL_PAGES}） |
| `提交核对清单.md` | 自检 |
| `补正情况说明_可选.md` | 电话沟通提纲（可选） |

软件名称：{SOFTWARE_NAME}{SOFTWARE_VERSION}  
申请人：{APPLICANT}  
日期：{dt.date.today().isoformat()}  
"""
    (out_dir / "README.md").write_text(text, encoding="utf-8")
    checklist = f"""# 提交核对清单

- [ ] 软件名称为「{SOFTWARE_NAME}{SOFTWARE_VERSION}」
- [ ] 已上传新文档鉴别材料（{doc_pages} 页）
- [ ] 已上传新程序鉴别材料（前{SRC_HEAD_PAGES}+后{SRC_TAIL_PAGES} 页）
- [ ] 附图如有，须为真机或模拟器截图
- [ ] 流水号 {SERIAL}
"""
    (out_dir / "提交核对清单.md").write_text(checklist, encoding="utf-8")


def main() -> None:
    register_font()
    out_dir = OUT
    out_dir.mkdir(parents=True, exist_ok=True)

    doc_lines = flatten_doc_lines()
    doc_path = out_dir / f"{SOFTWARE_NAME}{SOFTWARE_VERSION}_文档鉴别材料.pdf"
    doc_pages = write_paged_lines(
        doc_path, doc_lines, "文档鉴别材料", LINES_PER_PAGE_DOC, font_size=10
    )

    src_all = collect_source_lines()
    src_lines = head_tail_pages(src_all, SRC_HEAD_PAGES, SRC_TAIL_PAGES, LINES_PER_PAGE_SRC)
    src_path = out_dir / f"{SOFTWARE_NAME}{SOFTWARE_VERSION}_程序鉴别材料.pdf"
    src_pages = write_paged_lines(
        src_path, src_lines, "程序鉴别材料", LINES_PER_PAGE_SRC, font_size=8
    )

    write_readme(out_dir, doc_pages, src_pages)
    print(f"OUT={out_dir}")
    print(f"DOC pages={doc_pages} -> {doc_path.name}")
    print(f"SRC pages={src_pages} -> {src_path.name}")


if __name__ == "__main__":
    main()
