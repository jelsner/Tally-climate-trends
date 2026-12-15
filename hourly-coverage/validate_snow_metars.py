"""Check selected snow codes against cached original METAR texts for three dates.

This is a spot check of report content, not independent verification of snow on
the ground. No analysis observation is replaced by these validation records.
"""
import csv
import datetime as dt
import gzip
import hashlib
import json
from pathlib import Path
import re

REPO = Path(__file__).resolve().parent.parent
ROOT = REPO / 'local-data/hourly-weather/ghcnh-2026-12-15/snow-reports-v1'
PERIODS = (
    ('tlh_metar_validation_20100211_13.csv', '2010-02-11', '2010-02-14'),
    ('tlh_metar_validation_20170316.csv', '2017-03-16', '2017-03-17'),
    ('tlh_metar_validation_20201201.csv', '2020-12-01', '2020-12-02'),
)


def snow_token(metar):
    # Inspect current weather only, before remarks. Do not turn SNB/SNE remarks,
    # vicinity/blowing snow, runway SNOCLO, or a plain numeric 03 into snowfall.
    prefix = metar.split(' RMK ')[0]
    return any(re.fullmatch(r'[+-]?(?:MI|PR|BC|SH|TS|FZ)?(?:DZ|RA|SN|SG|IC|PL|GR|GS|UP)+', w)
               and 'SN' in w for w in prefix.split())


def main():
    assert snow_token('KTLH 120353Z -SNRA OVC080 06/M01 RMK SNB36')
    assert not snow_token('KTLH 120353Z CLR RMK SNE23')
    assert not snow_token('KTLH 120353Z VCSN BLSN RMK SNB36')
    wanted = []
    with gzip.open(ROOT / 'hourly_snow_primary.csv.gz', 'rt') as stream:
        for row in csv.DictReader(stream):
            if row['CredibleSnow'] != 'TRUE':
                continue
            actual = dt.datetime.fromisoformat(row['ActualEST']) + dt.timedelta(hours=5)
            stamp = actual.strftime('%Y-%m-%d %H:%M')
            for name, start, end in PERIODS:
                if start <= stamp[:10] < end:
                    wanted.append((name, stamp, row))
    rows, sources = [], []
    for name, start, end in PERIODS:
        path = ROOT / name
        if not path.exists():
            raise SystemExit('Missing cached validation download: ' + str(path))
        year, month, day = start.split('-')
        endyear, endmonth, endday = end.split('-')
        url = ('https://mesonet.agron.iastate.edu/cgi-bin/request/asos.py?station=TLH&data=metar'
               f'&year1={year}&month1={int(month)}&day1={int(day)}'
               f'&year2={endyear}&month2={int(endmonth)}&day2={int(endday)}'
               '&tz=Etc%2FUTC&format=onlycomma&latlon=no&elev=no&missing=M&trace=T'
               '&direct=no&report_type=3&report_type=4')
        sources.append(dict(file=name, url=url, sha256=hashlib.sha256(path.read_bytes()).hexdigest()))
        with path.open() as stream:
            by_stamp = {r['valid']: r for r in csv.DictReader(stream)}
        for filename, stamp, row in wanted:
            if filename != name:
                continue
            match = by_stamp.get(stamp)
            kind = 'exact' if match else 'not_found'
            offset = 0 if match else None
            if not match:
                target = dt.datetime.fromisoformat(stamp)
                nearest = sorted(((abs((dt.datetime.fromisoformat(k)-target).total_seconds()), k)
                                  for k in by_stamp), key=lambda item: (item[0], item[1]))
                if nearest and nearest[0][0] <= 600:
                    match = by_stamp[nearest[0][1]]
                    kind = 'nearest_within_10_minutes'
                    offset = (dt.datetime.fromisoformat(match['valid'])-target).total_seconds()/60
            text = match['metar'] if match else ''
            rows.append(dict(RawRow=row['RawRow'], NominalEST=row['NominalEST'], ActualUTC=stamp,
                             MetarFound=bool(match), CurrentSnowToken=snow_token(text),
                             MetarUTC=match['valid'] if match else '', MatchKind=kind,
                             OffsetMinutes=offset, Automated=' AUTO ' in text, RawMetar=text, SourceFile=name))
    assert rows
    with (ROOT / 'raw_metar_spot_checks.csv').open('w', newline='') as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)
    result = dict(purpose='Selected-date current snow-token cross-check; no data replacement or ground-truth certification',
                  sources=sources, selected_reports_checked=len(rows),
                  matched_reports=sum(r['MetarFound'] for r in rows),
                  exact_timestamp_matches=sum(r['MatchKind']=='exact' for r in rows),
                  matching_current_snow_tokens=sum(r['CurrentSnowToken'] for r in rows))
    manifest = ROOT / 'validation_manifest.json'
    if manifest.exists():
        old = json.loads(manifest.read_text())
        assert old['sources'] == sources, 'Validation source hash mismatch'
    manifest.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({k: v for k, v in result.items() if k != 'sources'}))


if __name__ == '__main__':
    main()
