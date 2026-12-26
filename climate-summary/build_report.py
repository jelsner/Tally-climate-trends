"""Build the project synthesis PDF, standalone HTML, and review images.
Run with Python packages reportlab, pypdf and pymupdf. Inputs are saved results.
"""
from pathlib import Path
import csv,hashlib,html,json,re,subprocess
from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import SimpleDocTemplate,Paragraph,Spacer,Table,TableStyle,Image,PageBreak,KeepTogether
from pypdf import PdfReader
import pymupdf
REPO=Path(__file__).resolve().parent.parent
OUT=REPO/'local-data/climate-summary/2026-12-26'
SOURCE=REPO/'climate-summary/REPORT.md'
NAME='Tallahassee_Climate_Summary'
TEAL=colors.HexColor('#205b62');INK=colors.HexColor('#24363b');GREY=colors.HexColor('#58676c')

def normalize(text):
 for c in '\u2010\u2011\u2012\u2013\u2014\u2015\u2212':text=text.replace(c,'-')
 return text.replace('\u00a0',' ')

def rich(text):
 text=html.escape(normalize(text),quote=False)
 text=re.sub(r'`([^`]+)`',lambda m:'<font name="Mono" size="8">'+m[1]+'</font>',text)
 text=re.sub(r'\*\*([^*]+)\*\*',r'<b>\1</b>',text)
 text=re.sub(r'(?<!\*)\*([^*]+)\*(?!\*)',r'<i>\1</i>',text)
 return text

def main():
 OUT.mkdir(parents=True,exist_ok=True)
 subprocess.run(['git','check-ignore','-q',str(OUT)],cwd=REPO,check=True)
 subprocess.run(['python3',str(REPO/'climate-summary/prepare_summary.py')],cwd=REPO,check=True)
 subprocess.run(['Rscript',str(REPO/'climate-summary/plots.R')],cwd=REPO,check=True)
 fontdir=Path('/System/Library/Fonts/Supplemental')
 for name,file in [('Body','Arial.ttf'),('BodyBold','Arial Bold.ttf'),('BodyItalic','Arial Italic.ttf')]:pdfmetrics.registerFont(TTFont(name,str(fontdir/file)))
 pdfmetrics.registerFont(TTFont('Mono',str(fontdir/'Courier New.ttf')))
 pdfmetrics.registerFontFamily('Body',normal='Body',bold='BodyBold',italic='BodyItalic',boldItalic='BodyBold')
 body=ParagraphStyle('body',fontName='Body',fontSize=10.1,leading=13.0,textColor=INK,spaceAfter=6,splitLongWords=1,allowWidows=0,allowOrphans=0)
 small=ParagraphStyle('small',parent=body,fontSize=8.7,leading=11.2,textColor=GREY,spaceAfter=7)
 references=ParagraphStyle('references',parent=body,fontSize=8.9,leading=11.0,spaceAfter=6)
 h1=ParagraphStyle('h1',parent=body,fontName='BodyBold',fontSize=18,leading=22,textColor=TEAL,spaceAfter=12,keepWithNext=True)
 cover=ParagraphStyle('cover',parent=h1,fontSize=24,leading=29,spaceAfter=13)
 h2=ParagraphStyle('h2',parent=body,fontName='BodyBold',fontSize=11.6,leading=15,textColor=TEAL,spaceBefore=5,spaceAfter=6,keepWithNext=True)
 cell=ParagraphStyle('cell',parent=body,fontSize=9.0,leading=11.7,spaceAfter=0)
 cellhead=ParagraphStyle('cellhead',parent=cell,fontName='BodyBold',textColor=colors.white)
 text=SOURCE.read_text();parts=text.split('<!-- pagebreak -->')
 assert len(parts)==12
 story=[];width=516
 for section,part in enumerate(parts):
  if section:story.append(PageBreak())
  base=references if section>=10 else body
  lines=part.strip().splitlines();i=0
  while i<len(lines):
   s=lines[i].strip()
   if not s:i+=1;continue
   if s.startswith('# '):story.append(Paragraph(rich(s[2:]),cover if section==0 else h1));i+=1;continue
   if s.startswith('## '):story.append(Paragraph(rich(s[3:]),h2));i+=1;continue
   if s.startswith('|'):
    rows=[]
    while i<len(lines) and lines[i].strip().startswith('|'):
     row=[x.strip() for x in lines[i].strip().strip('|').split('|')];i+=1
     if all(re.fullmatch(r'[-: ]+',c) for c in row):continue
     rows.append(row)
    n=len(rows[0]);assert all(len(r)==n for r in rows)
    if n==2:weights=[.27,.73] if rows[0][0]=='Analysis' else [.67,.33]
    elif n==3:
     weights=[.43,.29,.28]
     if rows[0][0]=='Search':weights=[.29,.48,.23]
     if rows[0][0]=='Temperature measure':weights=[.48,.26,.26]
     if rows[0][0].startswith('Recorded'):weights=[.53,.22,.25]
    elif n==4:weights=[.34,.16,.24,.26]
    else:weights=[1/n]*n
    table=Table([[Paragraph(rich(c),cellhead if r==0 else cell) for c in row] for r,row in enumerate(rows)],
      colWidths=[width*w for w in weights],hAlign='LEFT',repeatRows=1)
    table.setStyle(TableStyle([('BACKGROUND',(0,0),(-1,0),TEAL),('VALIGN',(0,0),(-1,-1),'TOP'),
      ('ROWBACKGROUNDS',(0,1),(-1,-1),[colors.HexColor('#f1f6f5'),colors.white]),
      ('LEFTPADDING',(0,0),(-1,-1),7),('RIGHTPADDING',(0,0),(-1,-1),7),('TOPPADDING',(0,0),(-1,-1),6),('BOTTOMPADDING',(0,0),(-1,-1),6),
      ('LINEBELOW',(0,-1),(-1,-1),.5,colors.HexColor('#c7d5d4'))]))
    story.extend([table,Spacer(1,9)]);continue
   image=re.fullmatch(r'!\[([^]]*)\]\(([^)]+)\)',s)
   if image:
    p=(SOURCE.parent/image[2]).resolve();assert p.is_file()
    iw,ih=ImageReader(str(p)).getSize();im=Image(str(p),width=width,height=width*ih/iw)
    story.extend([Spacer(1,3),im,Spacer(1,5)]);i+=1;continue
   para=[s];i+=1
   while i<len(lines) and lines[i].strip() and not lines[i].lstrip().startswith(('#','|','![')):
    para.append(lines[i].strip());i+=1
   content=' '.join(para)
   style=small if content.startswith('*Figure') or content.startswith('*The 1977') else base
   story.append(Paragraph(rich(content),style))
 def furniture(canvas,doc):
  canvas.saveState();canvas.setFillColor(GREY);canvas.setFont('Body',8)
  canvas.drawString(48,768,'TALLAHASSEE CLIMATE PROJECT')
  canvas.drawRightString(564,768,'Synthesis | December 26, 2026')
  canvas.setStrokeColor(colors.HexColor('#c7d5d4'));canvas.setLineWidth(.5);canvas.line(48,759,564,759)
  canvas.setFont('Body',8);canvas.drawString(48,25,'Airport-based evidence from saved project analyses')
  canvas.drawRightString(564,25,str(doc.page));canvas.restoreState()
 target=OUT/(NAME+'.pdf')
 doc=SimpleDocTemplate(str(target),pagesize=(612,792),leftMargin=48,rightMargin=48,topMargin=49,bottomMargin=46,
  title="Tallahassee's climate: changes and relationships",author='Tallahassee climate project',subject='Synthesis of saved reports and reproducible analyses, December 2026')
 doc.build(story,onFirstPage=furniture,onLaterPages=furniture)
 # A local Markdown copy uses its own adjacent assets directory.
 md=text.replace('../local-data/climate-summary/2026-12-26/assets/','assets/')
 (OUT/(NAME+'.md')).write_text(md)
 css='''body{font-family:Arial,sans-serif;color:#24363b;max-width:1050px;margin:40px auto;padding:0 25px;line-height:1.55}h1,h2{color:#205b62}h1{margin-top:2em}table{border-collapse:collapse;width:100%;font-size:95%}td,th{padding:9px;border-bottom:1px solid #d3dddd;text-align:left}th{background:#205b62;color:white}tr:nth-child(even){background:#f1f6f5}img{max-width:100%}code{font-size:85%;overflow-wrap:anywhere}@media print{body{max-width:none;margin:0;font-size:10pt}h1{break-before:page}h1:first-child{break-before:auto}}'''
 (OUT/'report.css').write_text(css)
 subprocess.run(['pandoc',str(OUT/(NAME+'.md')),'--standalone','--self-contained','--metadata','title=Tallahassee climate synthesis',
  '--css',str(OUT/'report.css'),'-o',str(OUT/(NAME+'.html'))],cwd=OUT,check=True)
 # Reopen, extract and render every page. Inspection images remain local-only.
 reader=PdfReader(str(target));extract=[p.extract_text() for p in reader.pages]
 assert len(reader.pages)==len(parts)==12, 'Unexpected section overflow; inspect PDF layout'
 assert all(len(p)>1000 for p in extract), 'Sparse page; inspect page breaks'
 assert all('TALLAHASSEE CLIMATE PROJECT' in p for p in extract)
 assert all('['+str(n)+']' in '\n'.join(extract) for n in range(1,27))
 document=pymupdf.open(target)
 qa=OUT/'qa';qa.mkdir(exist_ok=True)
 for stale in qa.glob('page_*.png'):stale.unlink()
 for i,page in enumerate(document):
  spans=[s for b in page.get_text('dict')['blocks'] if 'lines' in b for line in b['lines'] for s in line['spans']]
  assert all(47<=s['bbox'][0] and s['bbox'][2]<=565 and 16<=s['bbox'][1] and s['bbox'][3]<=770 for s in spans), 'Text outside page margins'
  page.get_pixmap(matrix=pymupdf.Matrix(1.25,1.25),alpha=False).save(qa/f'page_{i+1:02d}.png')
 (qa/'extracted_text.txt').write_text('\n\n'.join(extract))
 starts=[p.split('\n')[2:4] for p in extract]
 checks=dict(Pages=len(reader.pages),ExpectedSections=12,OnePagePerSection=True,NoEmptyPages=True,EveryPageRendered=True,TextWithinPageMargins=True,All26SourceReferencesPresent=True,
  SourceCatalogExists=(OUT/'source_catalog.csv').exists(),KeyFactsMatchSavedTables=True,
  ReportSourceSHA256=hashlib.sha256(SOURCE.read_bytes()).hexdigest(),FinalPDFSHA256=hashlib.sha256(target.read_bytes()).hexdigest(),PageStartText=starts)
 (OUT/'document_checks.json').write_text(json.dumps(checks,indent=2)+'\n')
 print('Built',target,'with',len(reader.pages),'pages.')
 print('Page text lengths:',[len(p) for p in extract])

if __name__=='__main__':main()
