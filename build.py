from pathlib import Path
def read(f):
    return Path(f).read_text(encoding='utf8')
demo=read('demo.html').replace('/*LEX*/',read('lex.js')).replace('/*ENGINE*/',read('engine.js'))
Path('Leaf.html').write_text(demo+'\n<!--\n'+read('Notices.txt')+'\n-->',encoding='utf8')
