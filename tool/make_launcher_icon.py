# WayU 런처 아이콘 생성 (자체 제작 — 규칙 1: 유료 스톡·폰트 에셋 금지).
#
# 도형만 쓴다(폰트 파일 불필요 → 라이선스 문제 없음):
#   · 배경    : 앱 테마 시드색 #1B6CA8 계열 그라데이션
#   · 골목 길 : 아래에서 위로 좁아지는 흰 길 + 계단 3칸 (흰여울·감천의 계단 골목)
#   · 스탬프  : 길 끝의 원형 핀 (체크인 = 스탬프)
#
# 안드로이드 레거시 아이콘은 정사각 비트맵이고 런처가 마스킹하므로,
# 요소를 중앙 78% 안에 두어 원형 마스크에서도 잘리지 않게 한다.

import os
from PIL import Image, ImageDraw

OUT = r"E:\Project_WayU\android\app\src\main\res"
SIZES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

BG_TOP = (27, 108, 168)      # #1B6CA8  앱 시드색
BG_BOTTOM = (11, 61, 102)    # 어두운 남색 — 바다
WHITE = (255, 255, 255)
SAND = (255, 214, 140)       # 스탬프 강조색


def _catmull_rom(ctrl, steps_per_seg=24):
    """제어점을 실제로 지나가는 매끄러운 곡선(정규화 좌표)을 돌려준다.

    구간마다 smoothstep을 쓰면 제어점에서 속도가 0이 되어 곡선이 토막져 보인다.
    Catmull-Rom은 접선이 이어져 그런 현상이 없다.
    """
    p = [ctrl[0]] + list(ctrl) + [ctrl[-1]]  # 양 끝 복제로 끝점을 지나가게
    out = []
    for i in range(len(p) - 3):
        p0, p1, p2, p3 = p[i], p[i + 1], p[i + 2], p[i + 3]
        for j in range(steps_per_seg):
            t = j / steps_per_seg
            t2, t3 = t * t, t * t * t
            out.append(
                tuple(
                    0.5
                    * (
                        2 * p1[k]
                        + (-p0[k] + p2[k]) * t
                        + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
                        + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3
                    )
                    for k in (0, 1)
                )
            )
    out.append(tuple(ctrl[-1]))
    return out


def draw_icon(px: int) -> Image.Image:
    # 4배 오버샘플링 후 축소 — 안티에일리어싱을 얻는다.
    s = px * 4
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # 배경: 라운드 사각 + 세로 그라데이션
    grad = Image.new("RGB", (1, s))
    gd = ImageDraw.Draw(grad)
    for y in range(s):
        t = y / max(1, s - 1)
        gd.point(
            (0, y),
            fill=(
                round(BG_TOP[0] + (BG_BOTTOM[0] - BG_TOP[0]) * t),
                round(BG_TOP[1] + (BG_BOTTOM[1] - BG_TOP[1]) * t),
                round(BG_TOP[2] + (BG_BOTTOM[2] - BG_TOP[2]) * t),
            ),
        )
    grad = grad.resize((s, s))

    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, s - 1, s - 1), radius=round(s * 0.22), fill=255
    )
    img.paste(grad, (0, 0), mask)
    d = ImageDraw.Draw(img)

    # 골목길 — 일정 굵기의 매끄러운 S자 곡선.
    # 굵기를 구간마다 바꾸면 이음매가 부풀어 뼈처럼 보인다(첫 시도에서 확인).
    # 48px에서는 계단 홈 같은 디테일도 노이즈가 되므로 넣지 않는다.
    ctrl = [
        (0.235, 0.885),
        (0.360, 0.800),
        (0.330, 0.680),
        (0.470, 0.610),
        (0.610, 0.560),
    ]
    pts = _catmull_rom(ctrl, steps_per_seg=24)

    # 리본을 **폴리곤 하나로** 채운다. d.line(joint="curve")는 이음매마다
    # 둥근 조각을 겹쳐 그려서 굵기가 들쭉날쭉해 보인다(두 번째 시도에서 확인).
    half = s * 0.0425
    left, right = [], []
    for i, (x, y) in enumerate(pts):
        px_, py_ = pts[max(0, i - 1)]
        nx_, ny_ = pts[min(len(pts) - 1, i + 1)]
        tx, ty = nx_ - px_, ny_ - py_
        length = (tx * tx + ty * ty) ** 0.5 or 1.0
        # 법선 = 접선을 90도 돌린 것
        ox, oy = -ty / length * half, tx / length * half
        left.append((s * x + ox, s * y + oy))
        right.append((s * x - ox, s * y - oy))
    d.polygon(left + right[::-1], fill=WHITE + (240,))
    # 양 끝 둥근 마감
    for cx_, cy_ in (pts[0], pts[-1]):
        d.ellipse(
            (
                s * cx_ - half,
                s * cy_ - half,
                s * cx_ + half,
                s * cy_ + half,
            ),
            fill=WHITE + (240,),
        )

    # 스탬프 — 길 끝의 목적지. 톱니(우편 소인) 테두리 + 체크.
    cx, cy, r = s * 0.655, s * 0.325, s * 0.175
    for k in range(24):  # 톱니
        import math as _m

        a = 2 * _m.pi * k / 24
        pr = r * 1.06
        d.ellipse(
            (
                cx + pr * _m.cos(a) - r * 0.055,
                cy + pr * _m.sin(a) - r * 0.055,
                cx + pr * _m.cos(a) + r * 0.055,
                cy + pr * _m.sin(a) + r * 0.055,
            ),
            fill=SAND,
        )
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=SAND)
    d.ellipse(
        (cx - r * 0.74, cy - r * 0.74, cx + r * 0.74, cy + r * 0.74),
        fill=(BG_BOTTOM[0], BG_BOTTOM[1], BG_BOTTOM[2], 255),
    )
    # 체크 — "여기 왔다"
    cw = round(s * 0.030)
    d.line(
        (
            cx - r * 0.40, cy + r * 0.02,
            cx - r * 0.09, cy + r * 0.33,
            cx + r * 0.44, cy - r * 0.34,
        ),
        fill=SAND,
        width=cw,
        joint="curve",
    )

    return img.resize((px, px), Image.LANCZOS)


for folder, px in SIZES.items():
    path = os.path.join(OUT, folder, "ic_launcher.png")
    draw_icon(px).save(path, "PNG", optimize=True)
    print(f"{folder}/ic_launcher.png  {px}x{px}  {os.path.getsize(path)} bytes")

# 미리보기(512) — 스토어·문서용, 앱에는 포함되지 않는다
prev = os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "icon_preview_512.png"
)
draw_icon(512).save(prev, "PNG")
print("preview:", prev)
