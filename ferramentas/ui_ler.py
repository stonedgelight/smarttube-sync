import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for m in re.finditer(r'<node [^>]*>',x):
    n=m.group(0); g=lambda k: (re.search(k+r'="([^"]*)"',n) or [None,''])[1]
    t,d,r,b,c=g('text'),g('content-desc'),g('resource-id'),g('bounds'),g('clickable')
    if t or d: print(repr(t),repr(d),r.split('/')[-1],b,c)
