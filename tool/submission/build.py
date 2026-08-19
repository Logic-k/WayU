# -*- coding: utf-8 -*-
"""공모전 제출서류 5종을 신청서식 hwpx에서 생성한다.

    py tool/submission/build.py [--out DIR] [--form 신청서식.hwpx]

공고 파일명 규칙이 `서류명_이름(팀명)`이라 **문서마다 파일이 하나**여야 한다.
원본 서식은 붙임1~4가 section0, 붙임5가 section1인 단일 파일이므로 여기서 쪼갠다.

**사람이 채워야 하는 칸은 비워 둔다** — 성명·생년월일·주소·연락처·이메일·서명은
지어낼 수 없는 개인정보다. 무엇을 채워야 하는지는 실행 후 출력되는 목록에 나온다.
"""
import argparse
import io
import os
import re
import shutil
import sys
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import hwpx as H
import content as C

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))

# 서식 원본을 저장소에 넣어 둔다 — 다운로드 폴더에 의존하면 언젠가 빌드가 깨진다.
DEFAULT_FORM = os.path.join(HERE, 'form.hwpx')


# --------------------------------------------------------------------------
def load(path):
    z = zipfile.ZipFile(path)
    order = [(i.filename, i.compress_type) for i in z.infolist()]
    data = {i.filename: z.read(i.filename) for i in z.infolist()}
    z.close()
    return order, data


def write_hwpx(path, order, data, images):
    """이미지는 BinData/에 넣고 content.hpf 매니페스트에 등록한다."""
    hpf = data['Contents/content.hpf'].decode('utf-8')
    # 이 문서에는 section0 하나만 남긴다.
    hpf = re.sub(r'<opf:item id="section1"[^>]*/>', '', hpf)
    hpf = re.sub(r'<opf:itemref idref="section1"[^>]*/>', '', hpf)
    items = ''.join(
        '<opf:item id="%s" href="BinData/%s.png" media-type="image/png" isEmbeded="1"/>' % (k, k)
        for k in sorted(images))
    hpf = hpf.replace('</opf:manifest>', items + '</opf:manifest>')
    data['Contents/content.hpf'] = hpf.encode('utf-8')

    rdf = data['META-INF/container.rdf'].decode('utf-8')
    rdf = re.sub(r'<rdf:Description[^>]*>(?:(?!</rdf:Description>).)*?section1\.xml.*?</rdf:Description>',
                 '', rdf, flags=re.S)
    rdf = re.sub(r'<rdf:Description rdf:about="Contents/section1\.xml">.*?</rdf:Description>',
                 '', rdf, flags=re.S)
    data['META-INF/container.rdf'] = rdf.encode('utf-8')

    # 커서 위치가 없어진 문단을 가리키면 한글이 놀란다. 처음으로 되돌린다.
    data['settings.xml'] = re.sub(
        rb'<ha:CaretPosition[^>]*/>', b'<ha:CaretPosition listIDRef="0" paraIDRef="0" pos="0"/>',
        data['settings.xml'])

    with zipfile.ZipFile(path, 'w') as z:
        for name, ctype in order:
            if name == 'Contents/section1.xml':
                continue
            zi = zipfile.ZipInfo(name, date_time=(2026, 8, 18, 0, 0, 0))
            zi.compress_type = ctype
            z.writestr(zi, data[name])
        for k in sorted(images):
            zi = zipfile.ZipInfo('BinData/%s.png' % k, date_time=(2026, 8, 18, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(zi, images[k])


# --------------------------------------------------------------------------
def split_section0(s0):
    """붙임1~4를 (제목표, 본문문단) 쌍으로 뽑아낸다."""
    head_end = s0.index('>', s0.index('<hs:sec')) + 1
    tail = s0.rindex('</hs:sec>')
    paras = H.toplevel(s0, 'hp:p', head_end, tail)

    def runs(idx):
        a, b = paras[idx]
        return [s0[x:y] for x, y in H.toplevel(s0, 'hp:run', H.open_tag_end(s0, a), b)]

    def tbls(run_xml):
        lo = H.open_tag_end(run_xml, 0)
        return [run_xml[a:b] for a, b in H.toplevel(run_xml, 'hp:tbl', lo, len(run_xml))]

    p0 = runs(0)
    secpr_run = p0[0]
    title1 = tbls(p0[1])[0]
    body1, title2 = tbls(runs(2)[0])
    title3 = tbls(runs(4)[0])[0]
    title4 = tbls(runs(6)[0])[0]
    return {
        'prefix': s0[:head_end], 'suffix': s0[tail:],
        'secpr_run': secpr_run,
        'p0_open': s0[paras[0][0]:H.open_tag_end(s0, paras[0][0])],
        'p0_lineseg': s0[s0.rindex('<hp:linesegarray', *paras[0]):paras[0][1] - len('</hp:p>')],
        'spacer': s0[paras[1][0]:paras[1][1]],
        'titles': {1: title1, 2: title2, 3: title3, 4: title4},
        'body1': body1,
        'bodies': {2: s0[paras[3][0]:paras[3][1]],
                   3: s0[paras[5][0]:paras[5][1]],
                   4: s0[paras[7][0]:paras[7][1]]},
    }


def run_of(tbl, charpr=H.CP_BODY):
    return '<hp:run charPrIDRef="%d">%s</hp:run>' % (charpr, tbl)


def assemble(part, title_tbl, body_xml, spacer=False):
    """첫 문단에 secPr을 유지한 채 붙임N 제목표 + 본문을 얹는다.

    [spacer]는 붙임1에만 준다. 원본에서 빈 문단이 붙임1 제목과 본문 사이에만 있고,
    붙임2~4에 이걸 넣으면 **본문 표가 한 쪽에 못 들어가 통째로 다음 장으로 밀린다**
    (제목만 있는 빈 첫 장이 생긴다 — PDF로 확인하고 잡았다).
    """
    first = (part['p0_open'] + part['secpr_run'] + run_of(title_tbl)
             + part['p0_lineseg'] + '</hp:p>')
    return (part['prefix'] + first + (part['spacer'] if spacer else '')
            + body_xml + part['suffix'])


# --------------------------------------------------------------------------
def fill_form(tbl):
    """붙임1 참가신청서 — 우리가 아는 것만 채운다."""
    def cell(row, col, text, cp=H.CP_BODY, pp=H.PP_CELL):
        w = H.cell_width(tbl_ref[0], row, col)
        tbl_ref[0] = H.replace_cell_body(
            tbl_ref[0], row, col,
            [H.para([(cp, ln)], pp, horzsize=w - 700, vertsize=950)
             for ln in text.split('\v')])
    tbl_ref = [tbl]
    cell(2, 1, C.TITLE, H.CP_BOLD)
    cell(3, 1, C.PITCH)
    cell(4, 4, '■ 개인    □ 팀', H.CP_BODY, H.PP_CELL_C)
    return tbl_ref[0]


def tick_consent(para_xml):
    """동의서의 '□ 동의함'을 '■ 동의함'으로. 제출 자체가 동의를 전제한다."""
    return para_xml.replace(
        '<hp:t>□ 동의함         □ 동의하지 않음</hp:t>',
        '<hp:t>■ 동의함         □ 동의하지 않음</hp:t>')


# --------------------------------------------------------------------------
def _cover_table(section):
    """기획서 표지 표(공모명/성명/연락처/제목)의 (xml, (start, end))."""
    head_end = section.index('>', section.index('<hs:sec')) + 1
    tail = section.rindex('</hs:sec>')
    paras = H.toplevel(section, 'hp:p', head_end, tail)
    a, b = paras[2]
    run = H.toplevel(section, 'hp:run', H.open_tag_end(section, a), b)[0]
    lo = H.open_tag_end(section, run[0])
    x, y = H.toplevel(section, 'hp:tbl', lo, run[1])[0]
    return section[x:y], (x, y)


def read_cover(path):
    """이미 채워진 기획서에서 성명(팀명)·연락처를 읽는다.

    **개인정보다.** 화면에 찍지 않고 그대로 새 파일에 옮겨 심기만 한다.
    사람이 같은 값을 두 번 입력하지 않게 하려는 것뿐이다.
    """
    if not os.path.exists(path):
        return None
    with zipfile.ZipFile(path) as z:
        if 'Contents/section0.xml' not in z.namelist():
            return None
        section = z.read('Contents/section0.xml').decode('utf-8')
    try:
        cover, _ = _cover_table(section)
    except (ValueError, IndexError):
        return None

    def cell_text(row, col):
        ca, cb = H.cell_ranges(cover)[row][col]
        return ''.join(re.findall(r'<hp:t>(.*?)</hp:t>', cover[ca:cb], re.S)).strip()

    name, contact = cell_text(1, 1), cell_text(1, 3)
    if not name and not contact:
        return None
    return {'name': name, 'contact': contact}


def carry_cover_into(section, cover):
    """새로 만든 기획서 표지에 [cover]의 성명·연락처를 심는다."""
    tbl, (x, y) = _cover_table(section)
    for (row, col), key in (((1, 1), 'name'), ((1, 3), 'contact')):
        value = cover.get(key, '')
        if not value:
            continue
        w = H.cell_width(tbl, row, col)
        tbl = H.replace_cell_body(
            tbl, row, col,
            [H.para([(H.CP_BODY, value)], H.PP_CELL_C,
                    horzsize=w - 700, vertsize=950)],
        )
    return section[:x] + tbl + section[y:]


def fill_proposal(s1, images):
    """붙임5 아이디어 기획서 — 표지 3칸 + 본문 4칸."""
    head_end = s1.index('>', s1.index('<hs:sec')) + 1
    tail = s1.rindex('</hs:sec>')
    paras = H.toplevel(s1, 'hp:p', head_end, tail)

    def only_tbl(idx):
        a, b = paras[idx]
        run = H.toplevel(s1, 'hp:run', H.open_tag_end(s1, a), b)[0]
        lo = H.open_tag_end(s1, run[0])
        x, y = H.toplevel(s1, 'hp:tbl', lo, run[1])[0]
        return s1[x:y], (x, y)

    out = s1
    edits = []

    # 표지 표: 아이디어 제목만 채운다(성명·연락처는 개인정보라 비워 둔다).
    cover, span = only_tbl(2)
    w = H.cell_width(cover, 2, 1)
    cover = H.replace_cell_body(cover, 2, 1, [
        H.para([(H.CP_HEAD, C.TITLE)], H.PP_CELL, horzsize=w - 700, vertsize=1150),
        H.para([(H.CP_SMALL, C.SUBTITLE)], H.PP_CELL, horzsize=w - 700, vertsize=850),
    ])
    edits.append((span, cover))

    # 본문 4칸: [3]=개요 [4]=세부 추진방안 [5]=기대효과 [6]=자유 기재
    for idx, blocks in ((3, C.overview(images)), (4, C.plan(images)),
                        (5, C.effects(images)), (6, C.freeform(images))):
        tbl, span = only_tbl(idx)
        w = H.cell_width(tbl, 1, 0)
        tbl = H.replace_cell_body(tbl, 1, 0, C.render(blocks, w - 700, images))
        edits.append((span, H.allow_page_split(tbl)))

    for (x, y), new in sorted(edits, reverse=True):
        out = out[:x] + new + out[y:]
    return out


# --------------------------------------------------------------------------
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--form', default=DEFAULT_FORM)
    ap.add_argument('--out', default=os.path.join(ROOT, 'submission'))
    ap.add_argument('--only', default='',
                    help='이 문자열이 든 문서만 다시 만든다 (예: 기획서)')
    ap.add_argument('--carry-cover', default='',
                    help='기획서 표지의 성명(팀명)·연락처를 이 hwpx에서 그대로 가져온다')
    a = ap.parse_args()

    if not os.path.exists(a.form):
        sys.exit('신청서식 hwpx를 찾을 수 없다: %s' % a.form)
    # **출력 폴더를 지우지 않는다.** 사람이 개인정보·서명을 채워 넣은 파일이
    # 여기 들어 있을 수 있다. 한 번 날려서 복구가 불가능해지는 실수를 막는다.
    os.makedirs(a.out, exist_ok=True)

    order, base = load(a.form)
    header = H.set_section_count(
        H.extend_header(base['Contents/header.xml'].decode('utf-8')), 1)
    s0 = base['Contents/section0.xml'].decode('utf-8')
    s1 = base['Contents/section1.xml'].decode('utf-8')
    part = split_section0(s0)

    images = C.load_images(os.path.join(ROOT, 'docs', 'screenshots'))

    docs = []
    # 붙임1 참가신청서
    docs.append(('참가신청서_[이름]',
                 assemble(part, part['titles'][1],
                          H.block_para(fill_form(part['body1']), horzsize=48188),
                          spacer=True),
                 {}))
    # 붙임2·3 동의서 / 붙임4 서약서
    for n, name in ((2, '개인정보 수집·이용 동의서_[이름]'),
                    (3, '출품작 제3자 공개·공유 동의서_[이름]'),
                    (4, '참가자 서약서_[이름]')):
        docs.append((name, assemble(part, part['titles'][n],
                                    tick_consent(part['bodies'][n])), {}))
    # 붙임5 아이디어 기획서
    docs.append(('아이디어 기획서_[이름]', fill_proposal(s1, images),
                 {k: v[0] for k, v in images.items()}))

    if a.carry_cover:
        cover = read_cover(a.carry_cover)
        if cover:
            docs = [
                (n, carry_cover_into(sec, cover) if '기획서' in n else sec, im)
                for n, sec, im in docs
            ]
            print('  표지 성명·연락처를 기존 파일에서 이월했다 (값은 출력하지 않음)')

    for name, section, imgs in docs:
        if a.only and a.only not in name:
            continue
        data = dict(base)
        data['Contents/header.xml'] = header.encode('utf-8')
        data['Contents/section0.xml'] = section.encode('utf-8')
        data['Preview/PrvText.txt'] = ('%s\n%s\n' % (name, C.TITLE)).encode('utf-8')
        path = os.path.join(a.out, name + '.hwpx')
        write_hwpx(path, order, data, imgs)
        print('  %-42s %8.1f KB' % (os.path.basename(path), os.path.getsize(path) / 1024.0))

    print('\n사람이 채워야 하는 칸:')
    for line in C.HUMAN_TODO:
        print('  - ' + line)


if __name__ == '__main__':
    main()
