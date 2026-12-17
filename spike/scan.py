"""S3.1 measurement: who reaches the runtime isolation checks in one arm64 Mach-O.
usage: scan.py <binary> [<symbol file, e.g. the dSYM's DWARF>] [--json out]"""
import bisect,collections,json,re,subprocess,sys
TARGETS=re.compile(r'_?(\$sScM?.*checkExpectedExecutor|.*_checkExpectedExecutor|_swift_task_isCurrentExecutor\w*|_swift_task_checkIsolated\w*)')
def run(*a): return subprocess.run(a,capture_output=True,text=True,check=True).stdout
J=sys.argv[sys.argv.index('--json')+1] if '--json' in sys.argv else None
args=[a for a in sys.argv[1:] if not a.startswith('--') and a!=J]
binp=args[0]; symp=args[1] if len(args)>1 else binp
# stubs + got
stubs={};got={};sect=''
for l in run('otool','-arch','arm64','-Iv',binp).splitlines():
    m=re.match(r'Indirect symbols for \((\w+),(\w+)\)',l)
    if m: sect=m.group(2); continue
    m=re.match(r'(0x[0-9a-f]+)\s+\d+\s+(\S+)',l)
    if m and re.search(r'checkExpectedExecutor|isCurrentExecutor|checkIsolated',m.group(2)):
        (stubs if 'stubs' in sect else got)[int(m.group(1),16)]=m.group(2)
syms=[]
for l in run('nm','-n','-arch','arm64',symp).splitlines():
    m=re.match(r'([0-9a-f]{16}) [tT] (\S+)',l)
    if m and not m.group(2).startswith(('ltmp','l_')): syms.append((int(m.group(1),16),m.group(2)))
syms=sorted(set(syms)); addrs=[a for a,_ in syms]
def owner(a):
    i=bisect.bisect_right(addrs,a)-1
    return syms[i][1] if i>=0 else '?'
# locally defined targets too (static copies)
local={a:n for a,n in syms if re.search(r'checkExpectedExecutor|isCurrentExecutor',n)}
tgt={**stubs,**local}
into=collections.defaultdict(set);calls=collections.Counter();kinds=collections.Counter();gotref=collections.Counter()
branch=re.compile(r'^\s*([0-9a-f]+):\s+(?:[0-9a-f]{8}\s+)?(\S+)\s+(.*)$')
adrp={}
refs=collections.defaultdict(set)  # address materialised by adrp+add -> referencing owners
for l in subprocess.Popen(['xcrun','objdump','-d','--no-show-raw-insn','--arch-name=arm64',binp],stdout=subprocess.PIPE,text=True).stdout:
    m=branch.match(l)
    if not m: continue
    a=int(m.group(1),16);op=m.group(2);rest=m.group(3)
    if op in('b','bl') or op.startswith('b.'):
        t=re.match(r'0x([0-9a-f]+)',rest)
        if t: into[int(t.group(1),16)].add(owner(a))
        if t and int(t.group(1),16) in tgt:
            o=owner(a); calls[(o,tgt[int(t.group(1),16)])]+=1; kinds[op]+=1
    elif op=='adrp':
        r=re.match(r'(x\d+), 0x([0-9a-f]+)',rest)
        if r: adrp[r.group(1)]=int(r.group(2),16)
    elif op=='add':
        r=re.match(r'(x\d+), (x\d+), #(0x[0-9a-f]+|\d+)',rest)
        if r and r.group(2) in adrp: refs[adrp[r.group(2)]+int(r.group(3),0)].add(owner(a))
    elif op=='ldr':
        r=re.match(r'x\d+, \[(x\d+), #(0x[0-9a-f]+|\d+)\]',rest)
        if r and r.group(1) in adrp and adrp[r.group(1)]+int(r.group(2),0) in got: gotref[owner(a)]+=1
names=sorted({o for o,_ in calls})
dem=subprocess.run(['xcrun','swift-demangle','--simplified'],input='\n'.join(n for n in names),capture_output=True,text=True).stdout.split('\n')
D=dict(zip(names,dem))
byaddr={n:a for a,n in syms}
out={'stubs':{hex(k):v for k,v in stubs.items()},'got':{hex(k):v for k,v in got.items()},'local':{hex(k):v for k,v in local.items()},
 'kinds':dict(kinds),'callers':len(names),'gotref':{k:v for k,v in gotref.items() if 'stub' not in k},
 'names':{n:D[n] for n in names},
 'refs':{n:sorted(refs.get(byaddr[n],())) for n in names if n in byaddr}}
second={}
for n in names:
    if 'TRScM' in n and n in byaddr:
        fw=sorted(into.get(byaddr[n],())); R={}
        for f in [n]+fw:
            for a,s in syms:
                if s==f or s.startswith(f+'.'): R.setdefault(s,set()).update(refs.get(a,()))
        second[n]={'forwarders':fw,'referenced_by':{k:sorted(v) for k,v in R.items()}}
out['second']=second
if J: json.dump(out,open(J,'w'),indent=1)
print('stubs',out['stubs'],'got',out['got'],'local',out['local']); print('branches',out['kinds'],'distinct callers',out['callers'],'GOT loads outside stubs',len(out['gotref']),list(out['gotref'].items())[:5])
