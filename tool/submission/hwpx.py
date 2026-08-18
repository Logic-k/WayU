# -*- coding: utf-8 -*-
"""HWPX(한글 문서) 저수준 조립기.

**왜 문자열 수술인가**: hwpx는 OWPML XML의 ZIP이다. ElementTree로 파싱-재직렬화하면
네임스페이스 접두사와 속성 순서가 바뀌어 한글이 열지 못할 위험이 있다. 그래서 원본
바이트를 최대한 보존하고 **필요한 부분만 잘라 붙인다.**

단위: HWPUNIT = 1/7200 inch. 즉 1pt = 100, 1mm = 283.46, 화면 1px(96dpi) = 75.
(px 환산은 참조 hwpx에서 실측 확인 — 264px 이미지의 orgSz가 19800이었다.)
"""
import re

HWPUNIT_PER_PT = 100
HWPUNIT_PER_PX = 75
HWPUNIT_PER_MM = 7200 / 25.4


# --------------------------------------------------------------------------
# 1. 깊이 인식 스캐너
# --------------------------------------------------------------------------
def toplevel(s, tag, lo=0, hi=None):
    """[lo,hi) 안에서 **깊이 0인** <tag>...</tag> 범위를 순서대로 돌려준다.

    문단·런은 표 셀 안에 다시 나타나므로 단순 정규식으로는 경계를 못 잡는다.
    자기닫힘 태그(<hp:run .../>)도 하나의 원소로 센다.
    """
    hi = len(s) if hi is None else hi
    out, depth, start, i = [], 0, None, lo
    pat = re.compile(r'<%s(?=[\s/>])|</%s\s*>' % (re.escape(tag), re.escape(tag)))
    while True:
        m = pat.search(s, i, hi)
        if not m:
            break
        if m.group(0).startswith('</'):
            depth -= 1
            if depth == 0:
                out.append((start, m.end()))
            i = m.end()
            continue
        end = s.index('>', m.end())
        if s[end - 1] == '/':                     # 자기닫힘
            if depth == 0:
                out.append((m.start(), end + 1))
        else:
            if depth == 0:
                start = m.start()
            depth += 1
        i = end + 1
    return out


def open_tag_end(s, a):
    return s.index('>', a) + 1


def esc(t):
    return t.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


# --------------------------------------------------------------------------
# 2. header.xml 확장 — 우리 서식(글자/문단/테두리) 추가
# --------------------------------------------------------------------------
# 원본이 쓰는 ID와 겹치지 않게 뒤에 붙인다(실측: charPr 0-84, paraPr 0-56, borderFill 1-37).
CP_BODY, CP_BOLD, CP_SMALL, CP_HEAD, CP_THEAD, CP_CAP, CP_MONO = 85, 86, 87, 88, 89, 90, 91
PP_BODY, PP_BULLET, PP_CELL, PP_CELL_C, PP_HEAD, PP_CAP = 57, 58, 59, 60, 61, 62
BF_CELL, BF_HEAD = 38, 39

_FONTBITS = (
    '<hh:fontRef hangul="{f}" latin="{f}" hanja="{f}" japanese="{f}" other="{f}" symbol="{f}" user="{f}"/>'
    '<hh:ratio hangul="100" latin="100" hanja="100" japanese="100" other="100" symbol="100" user="100"/>'
    '<hh:spacing hangul="{sp}" latin="{sp}" hanja="{sp}" japanese="{sp}" other="{sp}" symbol="{sp}" user="{sp}"/>'
    '<hh:relSz hangul="100" latin="100" hanja="100" japanese="100" other="100" symbol="100" user="100"/>'
    '<hh:offset hangul="0" latin="0" hanja="0" japanese="0" other="0" symbol="0" user="0"/>'
)
_TAILBITS = (
    '<hh:underline type="NONE" shape="SOLID" color="#000000"/>'
    '<hh:strikeout shape="NONE" color="#000000"/>'
    '<hh:outline type="NONE"/>'
    '<hh:shadow type="NONE" color="#B2B2B2" offsetX="10" offsetY="10"/>'
)


def _charpr(i, height, bold=False, color='#000000', font=3, spacing=-3):
    return (
        '<hh:charPr id="%d" height="%d" textColor="%s" shadeColor="none"'
        ' useFontSpace="0" useKerning="0" symMark="NONE" borderFillIDRef="1">'
        % (i, height, color)
        + _FONTBITS.format(f=font, sp=spacing)
        + ('<hh:bold/>' if bold else '')
        + _TAILBITS + '</hh:charPr>'
    )


def _parapr(i, align='LEFT', spacing=150, left=0, intent=0, prev=0, nxt=0):
    margin = ('<hh:margin><hc:intent value="%d" unit="HWPUNIT"/>'
              '<hc:left value="%d" unit="HWPUNIT"/><hc:right value="0" unit="HWPUNIT"/>'
              '<hc:prev value="%d" unit="HWPUNIT"/><hc:next value="%d" unit="HWPUNIT"/></hh:margin>'
              '<hh:lineSpacing type="PERCENT" value="%d" unit="HWPUNIT"/>'
              % (intent, left, prev, nxt, spacing))
    return (
        '<hh:paraPr id="%d" tabPrIDRef="0" condense="0" fontLineHeight="0" snapToGrid="0"'
        ' suppressLineNumbers="0" checked="0">'
        '<hh:align horizontal="%s" vertical="BASELINE"/>'
        '<hh:heading type="NONE" idRef="0" level="0"/>'
        '<hh:breakSetting breakLatinWord="KEEP_WORD" breakNonLatinWord="KEEP_WORD" widowOrphan="0"'
        ' keepWithNext="0" keepLines="0" pageBreakBefore="0" lineWrap="BREAK"/>'
        '<hh:autoSpacing eAsianEng="0" eAsianNum="0"/>'
        '<hp:switch><hp:case hp:required-namespace="http://www.hancom.co.kr/hwpml/2016/HwpUnitChar">'
        % (i, align)
        + margin + '</hp:case><hp:default>' + margin + '</hp:default></hp:switch>'
        '<hh:border borderFillIDRef="2" offsetLeft="0" offsetRight="0" offsetTop="0"'
        ' offsetBottom="0" connect="0" ignoreMargin="0"/></hh:paraPr>'
    )


def _borderfill(i, face=None):
    b = ''.join('<hh:%sBorder type="SOLID" width="0.12 mm" color="#000000"/>' % s
                for s in ('left', 'right', 'top', 'bottom'))
    fill = ('<hc:fillBrush><hc:winBrush faceColor="%s" hatchColor="#000000" alpha="0"/></hc:fillBrush>'
            % face if face else '')
    return ('<hh:borderFill id="%d" threeD="0" shadow="0" centerLine="NONE" breakCellSeparateLine="0">'
            '<hh:slash type="NONE" Crooked="0" isCounter="0"/>'
            '<hh:backSlash type="NONE" Crooked="0" isCounter="0"/>' % i + b + fill + '</hh:borderFill>')


def set_section_count(h, n=1):
    """header.xml의 secCnt를 실제 섹션 수에 맞춘다.

    **여기서 한 번 크게 물렸다.** 원본은 secCnt="2"(붙임1~4 / 붙임5)인데 섹션 하나만
    남기고 이 값을 그대로 두면 **한글이 파일을 아예 열지 않는다**(COM Open이 False).
    XML은 well-formed하고 hpf·rdf도 정상이라 파일만 봐서는 알 수 없었다.
    """
    return re.sub(r'secCnt="\d+"', 'secCnt="%d"' % n, h, count=1)


def extend_header(h):
    """header.xml에 우리 서식을 추가하고 itemCnt를 맞춘다.

    itemCnt를 안 맞추면 한글이 목록을 잘라 읽어 참조가 깨진다.
    """
    add_cp = (
        _charpr(CP_BODY, 950) + _charpr(CP_BOLD, 950, bold=True)
        + _charpr(CP_SMALL, 850) + _charpr(CP_HEAD, 1150, bold=True)
        + _charpr(CP_THEAD, 850, bold=True) + _charpr(CP_CAP, 800, color='#3C3C3C')
        + _charpr(CP_MONO, 900, font=2, spacing=0)          # 굴림체 — 흐름도용
    )
    add_pp = (
        _parapr(PP_BODY, 'JUSTIFY', 155, prev=50, nxt=50)
        + _parapr(PP_BULLET, 'JUSTIFY', 155, left=760, intent=-760, nxt=20)
        + _parapr(PP_CELL, 'LEFT', 130) + _parapr(PP_CELL_C, 'CENTER', 130)
        + _parapr(PP_HEAD, 'LEFT', 140, prev=280, nxt=80)
        + _parapr(PP_CAP, 'CENTER', 130, prev=30, nxt=140)
    )
    add_bf = _borderfill(BF_CELL) + _borderfill(BF_HEAD, '#EDEDED')

    def bump(tag, n, extra):
        nonlocal h
        m = re.search(r'<hh:%s itemCnt="(\d+)">' % tag, h)
        cnt = int(m.group(1)) + n
        h = h[:m.start()] + '<hh:%s itemCnt="%d">' % (tag, cnt) + h[m.end():]
        h = h.replace('</hh:%s>' % tag, extra + '</hh:%s>' % tag, 1)

    bump('borderFills', 2, add_bf)
    bump('charProperties', 7, add_cp)
    bump('paraProperties', 6, add_pp)
    return h


# --------------------------------------------------------------------------
# 3. 문단 / 표 / 그림 생성기
# --------------------------------------------------------------------------
_SEQ = [1000000]


def _nid():
    _SEQ[0] += 1
    return _SEQ[0]


def _lineseg(vertsize=950, horzsize=46000):
    return ('<hp:linesegarray><hp:lineseg textpos="0" vertpos="0" vertsize="%d" textheight="%d"'
            ' baseline="%d" spacing="%d" horzpos="0" horzsize="%d" flags="393216"/></hp:linesegarray>'
            % (vertsize, vertsize, int(vertsize * .85), int(vertsize * .5), horzsize))


def inline(text, base=CP_BODY, strong=CP_BOLD):
    """`**굵게**` 표기를 런 목록으로 나눈다."""
    out = [(strong if i % 2 else base, seg)
           for i, seg in enumerate(text.split('**')) if seg]
    return out or [(base, '')]


def para(runs, parapr=PP_BODY, horzsize=46000, vertsize=950):
    """runs = [(charPrID, text), ...] 또는 이미 만들어진 XML 문자열."""
    body = ''
    for r in runs:
        if isinstance(r, str):
            body += r
            continue
        cp, txt = r
        if txt == '':
            body += '<hp:run charPrIDRef="%d"/>' % cp
        else:
            t = esc(txt).replace('\n', '</hp:t><hp:lineBreak/><hp:t>')
            body += '<hp:run charPrIDRef="%d"><hp:t>%s</hp:t></hp:run>' % (cp, t)
    return ('<hp:p id="2147483648" paraPrIDRef="%d" styleIDRef="0" pageBreak="0"'
            ' columnBreak="0" merged="0">%s%s</hp:p>'
            % (parapr, body, _lineseg(vertsize, horzsize)))


def _cell(paras, w, h, col, row, borderfill, valign='CENTER'):
    return ('<hp:tc name="" header="0" hasMargin="1" protect="0" editable="0" dirty="0"'
            ' borderFillIDRef="%d">'
            '<hp:subList id="" textDirection="HORIZONTAL" lineWrap="BREAK" vertAlign="%s"'
            ' linkListIDRef="0" linkListNextIDRef="0" textWidth="0" textHeight="0"'
            ' hasTextRef="0" hasNumRef="0">%s</hp:subList>'
            '<hp:cellAddr colAddr="%d" rowAddr="%d"/>'
            '<hp:cellSpan colSpan="1" rowSpan="1"/>'
            '<hp:cellSz width="%d" height="%d"/>'
            '<hp:cellMargin left="340" right="340" top="141" bottom="141"/></hp:tc>'
            % (borderfill, valign, ''.join(paras), col, row, w, h))


def _estimate_height(text, width, charh=850):
    """셀 높이 추정.

    한글이 문서를 열 때 어차피 재계산하지만, 너무 작게 주면 첫 렌더가 눌려 보인다.
    한글 1자 ≈ 글자높이만큼의 폭을 먹는다고 보고 줄 수를 센다.
    """
    usable = max(width - 700, 1200)
    per_line = max(int(usable / (charh * 0.95)), 4)
    lines = 0
    for chunk in text.replace('**', '').split('\v'):
        weight = sum(2 if ord(c) > 0x2000 else 1 for c in chunk) / 2.0
        lines += max(1, int(-(-weight // per_line)))
    return int(lines * charh * 1.5) + 300


def table(rows, widths, header=True, char=CP_SMALL, headchar=CP_THEAD, aligns=None):
    """rows = [[셀문자열, ...], ...]. 셀 안 줄바꿈은 \\v. widths 합이 표 전체 폭."""
    total = sum(widths)
    aligns = aligns or ['L'] * len(widths)
    heights = [max(_estimate_height(c, w) for c, w in zip(cells, widths)) for cells in rows]
    trs = []
    for r, cells in enumerate(rows):
        tcs = ''
        for c, (txt, w) in enumerate(zip(cells, widths)):
            head = header and r == 0
            pp = PP_CELL_C if (head or aligns[c] == 'C') else PP_CELL
            cp = headchar if head else char
            ps = [para(inline(line, cp, headchar if head else CP_THEAD),
                       pp, horzsize=w - 700, vertsize=850)
                  for line in txt.split('\v')]
            tcs += _cell(ps, w, heights[r], c, r, BF_HEAD if head else BF_CELL)
        trs.append('<hp:tr>%s</hp:tr>' % tcs)
    # pageBreak="CELL": 긴 표는 쪽을 넘겨 이어져야 한다. "TABLE"이면 통째로 다음 장에
    #밀리고, 한 장보다 길면 **뒷부분이 잘려 사라진다**(실측으로 확인).
    return ('<hp:tbl id="%d" zOrder="0" numberingType="TABLE" textWrap="TOP_AND_BOTTOM"'
            ' textFlow="BOTH_SIDES" lock="0" dropcapstyle="None" pageBreak="CELL" repeatHeader="1"'
            ' rowCnt="%d" colCnt="%d" cellSpacing="0" borderFillIDRef="2" noAdjust="0">'
            '<hp:sz width="%d" widthRelTo="ABSOLUTE" height="%d" heightRelTo="ABSOLUTE" protect="0"/>'
            '<hp:pos treatAsChar="1" affectLSpacing="0" flowWithText="1" allowOverlap="0"'
            ' holdAnchorAndSO="0" vertRelTo="PARA" horzRelTo="COLUMN" vertAlign="TOP"'
            ' horzAlign="LEFT" vertOffset="0" horzOffset="0"/>'
            '<hp:outMargin left="0" right="0" top="140" bottom="200"/>'
            '<hp:inMargin left="0" right="0" top="0" bottom="0"/>%s</hp:tbl>'
            % (_nid(), len(rows), len(widths), total, sum(heights), ''.join(trs)))


def block_para(inner_xml, horzsize=46000, parapr=PP_BODY, charpr=CP_BODY):
    """표·그림처럼 런 안에 들어가는 개체를 담는 문단."""
    return ('<hp:p id="2147483648" paraPrIDRef="%d" styleIDRef="0" pageBreak="0"'
            ' columnBreak="0" merged="0"><hp:run charPrIDRef="%d">%s</hp:run>%s</hp:p>'
            % (parapr, charpr, inner_xml, _lineseg(950, horzsize)))


def picture(item_id, px_w, px_h, disp_w, comment=''):
    """<hp:pic> — 글자처럼 취급(treatAsChar=1)해서 문단 흐름에 얹는다."""
    ow, oh = px_w * HWPUNIT_PER_PX, px_h * HWPUNIT_PER_PX
    dw = int(disp_w)
    dh = int(disp_w * px_h / px_w)
    sc = float(dw) / ow
    nid = _nid()
    return (
        '<hp:pic id="%d" zOrder="0" numberingType="PICTURE" textWrap="TOP_AND_BOTTOM"'
        ' textFlow="BOTH_SIDES" lock="0" dropcapstyle="None" href="" groupLevel="0"'
        ' instid="%d" reverse="0">'
        '<hp:offset x="0" y="0"/><hp:orgSz width="%d" height="%d"/>'
        '<hp:curSz width="%d" height="%d"/><hp:flip horizontal="0" vertical="0"/>'
        '<hp:rotationInfo angle="0" centerX="%d" centerY="%d" rotateimage="1"/>'
        '<hp:renderingInfo><hc:transMatrix e1="1" e2="0" e3="0" e4="0" e5="1" e6="0"/>'
        '<hc:scaMatrix e1="%.6f" e2="0" e3="0" e4="0" e5="%.6f" e6="0"/>'
        '<hc:rotMatrix e1="1" e2="0" e3="0" e4="0" e5="1" e6="0"/></hp:renderingInfo>'
        '<hc:img binaryItemIDRef="%s" bright="0" contrast="0" effect="REAL_PIC" alpha="0"/>'
        '<hp:imgRect><hc:pt0 x="0" y="0"/><hc:pt1 x="%d" y="0"/>'
        '<hc:pt2 x="%d" y="%d"/><hc:pt3 x="0" y="%d"/></hp:imgRect>'
        '<hp:imgClip left="0" right="%d" top="0" bottom="%d"/>'
        '<hp:inMargin left="0" right="0" top="0" bottom="0"/>'
        '<hp:imgDim dimwidth="%d" dimheight="%d"/><hp:effects/>'
        '<hp:sz width="%d" widthRelTo="ABSOLUTE" height="%d" heightRelTo="ABSOLUTE" protect="0"/>'
        '<hp:pos treatAsChar="1" affectLSpacing="0" flowWithText="1" allowOverlap="0"'
        ' holdAnchorAndSO="0" vertRelTo="PARA" horzRelTo="COLUMN" vertAlign="TOP"'
        ' horzAlign="LEFT" vertOffset="0" horzOffset="0"/>'
        '<hp:outMargin left="0" right="0" top="0" bottom="0"/>'
        '<hp:shapeComment>%s</hp:shapeComment></hp:pic>'
        % (nid, nid, ow, oh, dw, dh, dw // 2, dh // 2, sc, sc, item_id,
           ow, ow, oh, oh, ow, oh, ow, oh, dw, dh, esc(comment)))


def image_row(items, total_width=46000):
    """그림 여러 장을 한 줄에 놓고 아래에 설명을 다는 표.

    items = [(item_id, px_w, px_h, caption), ...]
    표로 감싸는 이유: 그림과 설명이 페이지 경계에서 흩어지지 않게 묶기 위해서다.
    """
    n = len(items)
    w = total_width // n
    # 0.86배: 셀 폭을 꽉 채우면 한 줄 높이가 약 128 mm가 되어 **한 쪽에 한 줄밖에**
    # 못 들어가고 아래 반 쪽이 빈다. 조금 줄이면 두 줄이 들어간다.
    inner = int((w - 900) * 0.86)
    heights = []
    tcs = ''
    for c, (iid, pw, ph, cap) in enumerate(items):
        dh = int(inner * ph / pw)
        ps = [block_para(picture(iid, pw, ph, inner, cap), horzsize=inner,
                         parapr=PP_CELL_C, charpr=CP_BODY)]
        if cap:
            ps.append(para([(CP_CAP, cap)], PP_CAP, horzsize=inner, vertsize=800))
        heights.append(dh + (900 if cap else 0) + 500)
        tcs += _cell(ps, w, 0, c, 0, BF_CELL, valign='TOP')
    h = max(heights)
    tcs = re.sub(r'<hp:cellSz width="(\d+)" height="0"/>',
                 lambda m: '<hp:cellSz width="%s" height="%d"/>' % (m.group(1), h), tcs)
    # 그림 줄은 반대로 pageBreak="TABLE" — 그림이 쪽 경계에서 반 토막 나면 안 된다.
    # 한 줄 높이가 한 장보다 작으므로(약 112 mm) 통째로 넘겨도 잘리지 않는다.
    return ('<hp:tbl id="%d" zOrder="0" numberingType="TABLE" textWrap="TOP_AND_BOTTOM"'
            ' textFlow="BOTH_SIDES" lock="0" dropcapstyle="None" pageBreak="TABLE" repeatHeader="0"'
            ' rowCnt="1" colCnt="%d" cellSpacing="0" borderFillIDRef="2" noAdjust="0">'
            '<hp:sz width="%d" widthRelTo="ABSOLUTE" height="%d" heightRelTo="ABSOLUTE" protect="0"/>'
            '<hp:pos treatAsChar="1" affectLSpacing="0" flowWithText="1" allowOverlap="0"'
            ' holdAnchorAndSO="0" vertRelTo="PARA" horzRelTo="COLUMN" vertAlign="TOP"'
            ' horzAlign="LEFT" vertOffset="0" horzOffset="0"/>'
            '<hp:outMargin left="0" right="0" top="200" bottom="200"/>'
            '<hp:inMargin left="0" right="0" top="0" bottom="0"/><hp:tr>%s</hp:tr></hp:tbl>'
            % (_nid(), n, total_width, h, tcs))


# --------------------------------------------------------------------------
# 4. 기존 표의 셀 내용 갈아끼우기
# --------------------------------------------------------------------------
def allow_page_split(tbl):
    """서식 원본의 바깥 표가 쪽을 넘길 수 있게 푼다.

    원본은 `pageBreak="TABLE"` + `treatAsChar="1"` + `noAdjust="1"`이다. 글자처럼
    취급되는 표는 **쪽 경계에서 나뉘지 못하고, 한 장을 넘는 내용은 잘려 사라진다.**
    (실제로 세부 추진방안 절반이 통째로 없어지는 것을 PDF로 확인하고 잡았다.)
    `noAdjust="0"`은 셀 높이를 내용에 맞게 다시 잡으라는 뜻이다.
    """
    head_end = tbl.index('<hp:tr')
    head = tbl[:head_end]
    head = head.replace('pageBreak="TABLE"', 'pageBreak="CELL"', 1)
    head = head.replace('noAdjust="1"', 'noAdjust="0"', 1)
    head = head.replace('treatAsChar="1"', 'treatAsChar="0"', 1)
    head = head.replace('flowWithText="0"', 'flowWithText="1"', 1)
    return head + tbl[head_end:]


def cell_ranges(tbl):
    """표 XML에서 [행][열] 셀의 (start, end)를 돌려준다(중첩 표는 건너뛴다)."""
    inner_lo = open_tag_end(tbl, 0)
    rows = []
    for a, b in toplevel(tbl, 'hp:tr', inner_lo, tbl.rindex('</hp:tbl>')):
        rows.append(toplevel(tbl, 'hp:tc', open_tag_end(tbl, a), b))
    return rows


def replace_cell_body(tbl, row, col, paras):
    """셀 안 <hp:subList>의 문단 전체를 [paras]로 바꾼다."""
    a, b = cell_ranges(tbl)[row][col]
    sub = toplevel(tbl, 'hp:subList', open_tag_end(tbl, a), b)[0]
    lo = open_tag_end(tbl, sub[0])
    hi = tbl.rindex('</hp:subList>', sub[0], sub[1])
    return tbl[:lo] + ''.join(paras) + tbl[hi:]


def cell_width(tbl, row, col):
    a, b = cell_ranges(tbl)[row][col]
    return int(re.search(r'<hp:cellSz width="(\d+)"', tbl[a:b]).group(1))
