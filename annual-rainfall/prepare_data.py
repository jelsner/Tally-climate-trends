"""Parse and audit daily precipitation, preserving native values and flags."""
from pathlib import Path
from collections import Counter
import calendar
import csv
import datetime as dt
import hashlib
import json
import subprocess

REPO = Path(__file__).resolve().parent.parent
CODE = Path(__file__).resolve().parent
ROOT = REPO / 'local-data/daily-weather/ghcnd-2026-12-15'
OUT = ROOT / 'annual-rainfall-v1'
STATION = 'USW00093805'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def parse_lines(lines):
    rows, multiday = {}, []
    for line in lines:
        s = line.rstrip('\r\n')
        if len(s) != 269 or s[:11] != STATION:
            raise ValueError('Unexpected fixed-width station record')
        element = s[17:21]
        if element not in ('PRCP', 'MDPR', 'DAPR', 'DWPR'):
            continue
        year, month = int(s[11:15]), int(s[15:17])
        ndays = calendar.monthrange(year, month)[1]
        for i in range(31):
            start = 21+8*i
            value = int(s[start:start+5])
            mflag, qflag, sflag = s[start+5:start+8]
            if i >= ndays:
                assert value == -9999, 'Nonmissing value in calendar padding'
                continue
            date = dt.date(year, month, i+1).isoformat()
            row = dict(DATE=date, RawTenthsMM=value, MFlag=mflag, QFlag=qflag, SFlag=sflag)
            if element == 'PRCP':
                if date in rows:
                    raise ValueError('Duplicate PRCP date: '+date)
                rows[date] = row
            elif value != -9999:
                multiday.append(dict(Element=element, **row))
    return rows, multiday


def valid(row, presumed_zero=False):
    if row is None:
        return False
    v, m, q = row['RawTenthsMM'], row['MFlag'].strip(), row['QFlag'].strip()
    if m == 'T' and v not in (-9999, 0):
        raise ValueError('Nonzero numeric trace amount')
    if v < 0 or q:
        return False
    return m in ('', 'T') or (presumed_zero and m == 'P' and v == 0)


def write_csv(name, rows, fields=None):
    rows = list(rows)
    if fields is None:
        fields = list(rows[0])
    with (OUT/name).open('w', newline='') as stream:
        w = csv.DictWriter(stream, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)


def tests():
    def row(v, m=' ', q=' '):
        return dict(RawTenthsMM=v, MFlag=m, QFlag=q, SFlag='0')
    assert valid(row(254)) and 254/254 == 1
    assert valid(row(0, 'T')) and not valid(row(-9999))
    assert not valid(row(0, 'P')) and valid(row(0, 'P'), True)
    assert not valid(row(1, 'P'), True) and not valid(row(100, q='D'))
    values = [row(1), row(-9999), row(0, 'T'), row(0, 'P')]+[row(0)]*25
    header = STATION+'200002PRCP'
    line = header+''.join(f"{r['RawTenthsMM']:5d}{r['MFlag']}{r['QFlag']}{r['SFlag']}" for r in values)
    line += ' '*(269-len(line))
    # Padding must use a missing sentinel, not arbitrary blank values.
    line = line[:21+29*8]+''.join(f'{-9999:5d}   ' for _ in range(2))
    parsed, intervals = parse_lines([line])
    assert len(parsed) == 29 and '2000-02-29' in parsed and not intervals
    assert parsed['2000-02-01']['RawTenthsMM'] == 1
    assert not valid(parsed['2000-02-02'])


def main():
    tests()
    subprocess.run(['python3', str(CODE/'download.py')], check=True)
    OUT.mkdir(parents=True, exist_ok=True)
    if subprocess.run(['git', 'check-ignore', '-q', str(OUT)], cwd=REPO).returncode:
        raise SystemExit('Analysis output must be Git-ignored')
    frozen = REPO/'extension-2026/data'
    archive_manifest = json.loads((frozen/'source_manifest.json').read_text())
    for name in ('USW00093805.dly','NOAA_LCD_2025_08.pdf','HOMR_USW00093805_elements.json'):
        assert digest(frozen/name) == archive_manifest[name]['sha256'], 'Prior source hash mismatch'
    paths = dict(daily=ROOT/'USW00093805.dly', readme=ROOT/'ghcnd_readme.txt',
                 download_manifest=ROOT/'download_manifest.json', old_daily=frozen/'USW00093805.dly',
                 lcd_aug2025=frozen/'NOAA_LCD_2025_08.pdf',
                 station_history=frozen/'HOMR_USW00093805_elements.json',
                 reference_statistics=REPO/'winter-warming/statistics.R', design=CODE/'DESIGN.md')
    inputs = {key:dict(path=str(path),sha256=digest(path)) for key,path in paths.items()}
    manifest = OUT/'input_manifest.json'
    if manifest.exists():
        assert json.loads(manifest.read_text()) == inputs, 'Analysis input hash mismatch; prepare a new version'
    else:
        manifest.write_text(json.dumps(inputs, indent=2)+'\n')
    raw, multi = parse_lines(paths['daily'].open())
    old, old_multi = parse_lines(paths['old_daily'].open())
    if multi:
        write_csv('multiday_precipitation_review.csv', multi)
        raise SystemExit('Resolve multiday accumulation accounting before annual summation')
    assert not old_multi
    write_csv('multiday_precipitation_review.csv', [], ['Element','DATE','RawTenthsMM','MFlag','QFlag','SFlag'])
    unsupported = sorted({r['MFlag'].strip() for r in raw.values()}-{'','T','P'})
    assert not unsupported, 'Review measurement/accumulation flags: '+str(unsupported)
    assert all(r['RawTenthsMM'] == -9999 or r['RawTenthsMM'] >= 0 for r in raw.values())
    last = max(d for d,r in raw.items() if valid(r))
    old_last = max(d for d,r in old.items() if valid(r))
    changes = []
    keys = ('RawTenthsMM','MFlag','QFlag','SFlag')
    for date in sorted(set(raw)|set(old)):
        a,b = old.get(date),raw.get(date)
        if a == b:
            continue
        kind = 'HistoricalRevision' if date<=old_last else 'NewObservationOrMonthlyPadding'
        changes.append(dict(DATE=date,Kind=kind,**{'Old'+k:a[k] if a else '' for k in keys},
                            **{'New'+k:b[k] if b else '' for k in keys}))
    write_csv('daily_snapshot_changes.csv', changes,
              ['DATE','Kind']+['Old'+k for k in keys]+['New'+k for k in keys])
    supplement_date = '2025-08-18'
    original = raw.get(supplement_date)
    supplement_applied = not valid(original)
    if not supplement_applied:
        assert original['RawTenthsMM'] == 0, 'Provider now differs from LCD trace; review source revision'
    supplement = dict(DATE=supplement_date,TenthsMM=0,Inches=0,Trace=True,Applied=supplement_applied,
                      OriginalNative=original['RawTenthsMM'] if original else '',
                      SourceFile=str(paths['lcd_aug2025']),
                      SourceURL=archive_manifest['NOAA_LCD_2025_08.pdf']['url'],
                      Evidence='NOAA LCD v2 August 2025 daily summary, row 18 TLC T; generated 2026-04-01',
                      Reason='Official reported trace supplements one missing PRCP date; not an assumed dry day')
    write_csv('supplement_ledger.csv', [supplement])
    daily = []
    date = dt.date(1940,1,1)
    while date <= dt.date(2026,12,31):
        s = date.isoformat();r = raw.get(s)
        strict = valid(r);allow_p = valid(r, True);sup = s==supplement_date and supplement_applied
        native = r['RawTenthsMM'] if r else None
        reason = ('outside_observed_start' if s<min(raw) else 'after_last_valid_observation' if s>last
                  else 'no_PRCP_record' if r is None else 'missing' if native == -9999
                  else 'provider_QC_'+r['QFlag'].strip() if r['QFlag'].strip()
                  else 'missing_presumed_zero' if r['MFlag'].strip()=='P' else '')
        row = dict(DATE=s,Year=date.year,Month=date.month,Day=date.day,RecordExists=r is not None,
                   RawTenthsMM=native,MFlag=r['MFlag'] if r else '',QFlag=r['QFlag'] if r else '',
                   SFlag=r['SFlag'] if r else '',ProviderValid=strict,PrimaryValid=strict or sup,
                   PresumedZeroValid=allow_p or sup,ProviderTenthsMM=native if strict else None,
                   PrimaryTenthsMM=native if strict else 0 if sup else None,
                   PresumedZeroTenthsMM=native if allow_p else 0 if sup else None,
                   Trace=bool(r and r['MFlag'].strip()=='T'),PrimaryTrace=bool((r and r['MFlag'].strip()=='T') or sup),
                   Supplement=sup,ProviderIssue=reason,
                   PrimaryIssue='' if strict or sup else reason,
                   PrimarySource='NOAA_LCD_2025_08_trace' if sup else 'GHCNd_daily' if strict else 'unavailable')
        daily.append(row);date += dt.timedelta(days=1)
    write_csv('daily_precipitation_audit.csv', daily)
    write_csv('primary_invalid_dates.csv', (r for r in daily if not r['PrimaryValid']), list(daily[0]))
    assert all(r['PrimaryTenthsMM'] is None or r['PrimaryTenthsMM']>=0 for r in daily)
    # A source-based trace is zero only at numeric measurement precision.
    aug = [r for r in daily if r['DATE'].startswith('2025-08')]
    assert len(aug)==31 and all(r['PrimaryValid'] for r in aug)
    aug_in = sum(r['PrimaryTenthsMM'] for r in aug)/254
    assert abs(aug_in-7.18)<.025, 'Supplemented month differs materially from printed LCD total'
    flags = Counter((r['MFlag'],r['QFlag'],r['SFlag']) for r in raw.values())
    write_csv('precipitation_flag_inventory.csv',
              (dict(MFlag=k[0],QFlag=k[1],SFlag=k[2],Days=v) for k,v in sorted(flags.items())))
    metadata = json.loads(paths['station_history'].read_text())['stationCollection']['stations'][0]
    history = []
    for e in metadata['elements']:
        if e['element']=='PRECIP':
            history.append(dict(Begin=e['date']['beginDate'],End=e['date']['endDate'],
                Frequency=e['frequency'],Program=e['dataProgram'],ObservationTime=e['observationTime'],
                Equipment=e['equipment']['equipment'],EquipmentMods=e['equipment'].get('equipmentMods',''),
                Reporting=e['reportingMethod']))
    write_csv('precipitation_equipment_history.csv', history)
    write_csv('station_relocations.csv',
              (dict(Date=v['date'],Event=v['relocation']) for v in metadata['relocations']))
    summary = dict(station=STATION,snapshot='2026-12-15',first_PRCP_record=min(raw),last_valid_PRCP=last,
                   primary_supplement_applied=supplement_applied,aug2025_inches=aug_in,
                   aug2025_printed_inches=7.18,known_multiday_accumulations=len(multi),
                   historical_revisions=sum(r['Kind']=='HistoricalRevision' for r in changes),
                   source_flags_preserved=True,strict_zero_assumptions=False,
                   metadata_snapshot='2026-10-22',parser_tests_passed=True)
    (OUT/'preparation_summary.json').write_text(json.dumps(summary,indent=2)+'\n')
    print('Daily precipitation prepared; last valid date:', last)
    print('Historical PRCP revisions versus October snapshot:', summary['historical_revisions'])
    print('August 18 trace supplement applied:', supplement_applied)


if __name__ == '__main__':
    main()
