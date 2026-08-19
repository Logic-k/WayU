# -*- coding: utf-8 -*-
"""부산관광공사 시티투어 공공데이터 2종 → assets/citytour/city_tour.json.

    python tool/make_citytour_asset.py

입력(원본을 tool/data/에 넣어 두어 재현 가능하게 했다):
  · 부산관광공사_시티투어노선안내 (data.go.kr 15139527, XLSX)
  · 부산관광공사_시티투어이용안내 (data.go.kr 15139526, CSV, cp949)
  둘 다 제공기관 부산관광공사(시티투어팀), 이용허락 제1유형(출처표시).

**왜 이 데이터가 핵심인가**: 노선표에 우리 두 대상 지역이 **실제 정류장으로 들어 있다.**
  · 그린라인   → 흰여울 문화마을 (하루 9회)
  · 오렌지라인 → 감천문화마을(감천사거리) (하루 6회)
  · 서부산테마 → 감천문화마을에 **자유시간 1시간**을 준다
따라서 "몇 시에 도착해 몇 분을 쓸 수 있는가"가 이 데이터로 정해진다. 플래너의
시간 예산이 곧 시티투어 시간표다.

한컴 셀(HCell)이 만든 xlsx라 XML 태그에 `x:` 접두사가 붙는다. openpyxl은
스타일 인덱스에서 예외를 내므로 ZIP을 직접 읽는다.
"""
import csv
import io
import json
import os
import re
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
XLSX = os.path.join(HERE, 'data', 'bto_citytour_route_15139527.xlsx')
USE_CSV = os.path.join(HERE, 'data', 'bto_citytour_use_15139526.csv')
OUT = os.path.join(ROOT, 'assets', 'citytour', 'city_tour.json')

# 노선표의 정류장 이름 → 우리 지역 id. 표기가 미묘하게 달라 부분일치로 잡는다.
REGION_STOP = {
    'huinnyeoul': '흰여울',
    'gamcheon': '감천문화마을',
}


def sheet_rows(z, sheet_path, shared):
    x = z.read(sheet_path).decode('utf-8')
    out = []
    for _rnum, rx in re.findall(r'<x:row[^>]*r="(\d+)"[^>]*>(.*?)</x:row>', x, re.S):
        cells = []
        for m in re.finditer(r'<x:c r="([A-Z]+)\d+"([^>]*)>(.*?)</x:c>', rx, re.S):
            _ref, attrs, body = m.groups()
            v = re.search(r'<x:v>(.*?)</x:v>', body, re.S)
            if not v:
                continue
            cells.append(shared[int(v.group(1))] if 't="s"' in attrs else v.group(1))
        if cells:
            out.append(cells)
    return out


def hhmm(value):
    """엑셀 시리얼 시각(0~1) → "HH:MM". 숫자가 아니면 None."""
    try:
        f = float(value)
    except (TypeError, ValueError):
        return None
    if not 0 <= f < 1:
        return None
    total = int(round(f * 24 * 60))
    return '%02d:%02d' % (total // 60, total % 60)


def main():
    z = zipfile.ZipFile(XLSX)
    wbx = z.read('xl/workbook.xml').decode('utf-8')
    names = re.findall(r'<x:sheet name="([^"]+)"', wbx)
    sx = z.read('xl/sharedStrings.xml').decode('utf-8')
    shared = [''.join(re.findall(r'<x:t[^>]*>(.*?)</x:t>', si, re.S))
              for si in re.findall(r'<x:si>(.*?)</x:si>', sx, re.S)]
    sheets = sorted(n for n in z.namelist()
                    if re.match(r'xl/worksheets/sheet\d+\.xml$', n))

    routes = []
    for idx, path in enumerate(sheets):
        title = names[idx] if idx < len(names) else path
        rows = sheet_rows(z, path, shared)
        if not rows:
            continue
        route = {
            'name': re.sub(r'\(노선안내\)$', '', title).strip(),
            'stops': [],
        }
        for cells in rows[1:]:
            stop = cells[0].strip()
            times = [hhmm(c) for c in cells[1:]]
            times = [t for t in times if t]
            entry = {'stop': stop}
            if times:
                entry['times'] = times
            else:                                  # "경 유" 같은 비정차
                entry['note'] = ' '.join(c.strip() for c in cells[1:2]).strip()
            route['stops'].append(entry)
        routes.append(route)

    # 서부산테마는 도착/자유시간/출발 3열이라 별도로 자유시간을 뽑는다.
    free_time = {}
    for r in routes:
        if '서부산' not in r['name']:
            continue
        for s in r['stops']:
            for rid, needle in REGION_STOP.items():
                if needle in s['stop'] and s.get('times'):
                    # [도착, 출발] 형태. 사이 시간이 자유시간이다.
                    if len(s['times']) >= 2:
                        a, b = s['times'][0], s['times'][-1]
                        mins = ((int(b[:2]) * 60 + int(b[3:]))
                                - (int(a[:2]) * 60 + int(a[3:])))
                        free_time[rid] = {
                            'route': r['name'], 'arrive': a, 'depart': b,
                            'minutes': mins,
                        }

    # 지역별 정차 시각 색인 — 앱이 실제로 읽는 부분.
    by_region = {}
    for rid, needle in REGION_STOP.items():
        found = []
        for r in routes:
            for s in r['stops']:
                if needle in s['stop'] and s.get('times'):
                    found.append({
                        'route': r['name'],
                        'stop': s['stop'],
                        'times': s['times'],
                    })
        entry = {'arrivals': found}
        if rid in free_time:
            entry['freeTime'] = free_time[rid]
        by_region[rid] = entry

    # 이용안내 CSV (cp949)
    with io.open(USE_CSV, 'rb') as fh:
        text = fh.read().decode('cp949')
    usage = {}
    for row in csv.reader(io.StringIO(text)):
        if len(row) >= 2 and row[0].strip() and row[0].strip() != '구분':
            usage[row[0].strip()] = row[1].strip()

    # 운행 요일을 기계가 읽을 수 있는 형태로. 원문: "수~일 주5일 운행(월, 화 휴무)"
    closed = []
    m = re.search(r'\(([^)]*휴무[^)]*)\)', usage.get('운행일', ''))
    if m:
        closed = [t.strip() for t in re.split(r'[,·]', m.group(1).replace('휴무', ''))
                  if t.strip()]

    data = {
        'source': 'bto-citytour:15139527+15139526',
        'sourceName': '부산관광공사 시티투어 노선안내·이용안내',
        'provider': '부산관광공사',
        'license': '공공저작물 제1유형(출처표시)',
        'closedDays': closed,
        'usage': usage,
        'routes': routes,
        'byRegion': by_region,
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with io.open(OUT, 'w', encoding='utf-8') as fh:
        json.dump(data, fh, ensure_ascii=False, indent=2)
        fh.write('\n')

    print('wrote %s (%.1f KB)' % (OUT, os.path.getsize(OUT) / 1024.0))
    print('  노선 %d개, 휴무 %s' % (len(routes), closed))
    for rid, v in by_region.items():
        n = sum(len(a['times']) for a in v['arrivals'])
        ft = v.get('freeTime')
        print('  %-12s 정차 %d회%s' % (
            rid, n, ('  자유시간 %d분(%s)' % (ft['minutes'], ft['route'])) if ft else ''))


if __name__ == '__main__':
    main()
