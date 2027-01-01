"""Run a targeted regression in two *prepared, isolated* local copies.
Usage: python tests/cargo/check.py QA_ROOT LABEL ZIP [all|rails|bank|aircase|delivery|capacity|edge|late|rotate|parallel|bike|piano|race|spills|events|layers|flight|basin|gust|boarding|awake|ecosystem]
"""
from __future__ import annotations
from pathlib import Path
import hashlib
import math
import re
import socket
import subprocess as sp
import sys
import time
import zipfile
import psutil

HERE = Path(__file__).resolve().parent
ROOT: Path
SIDES = ("host", "guest")
CASES = {
    "flight": (), "basin": (), "gust": (), "boarding": (), "awake": (), "ecosystem": (),
    "rails": (), "aircase": (), "delivery": (), "bank": (), "layers": (), "events": (), "spills": (), "edge": ("piano",), "late": (), "capacity": (),
    "parallel": ("parallel", "take", "reload"),
    "bike": ("bike",),
    "piano": ("piano",),
    "race": ("race",),
    "rotate": ("blockleft", "blockright", "rotate"),
    "all": ("parallel", "bike", "unbike", "piano", "race"),
}
HASHES = {
    "TrashJet-Win64-Shipping.exe": "36f6ccd0096d16670a583c209e329642fbbac1774858d26d51eeb43b1fad5c0e",
    "dwmapi.dll": "21fafb3e49958e2b16721d57d5c1af3efcaaae6d91a430bb6124a67e80f5fb42",
    "ue4ss/UE4SS.dll": "3843d81a8280096b0de3c750eebf15507e374c250dc551cbf07e7be7acc1e2ba",
}
STOP = ("[A38] CASE_ERROR", "[A38] ULD_FAIL", "[A38] BANK_STUCK", "[A38] JOIN_FAIL", "[A38] GRID_FAIL", "[A38] FIXED_FAIL", "[A38] EXCEPTION", "[A38] MP_ERROR", "[A38] MP_INPUT_ERROR",
        "[A38] MP_LEFT", "[A38] MP_PUBLIC", "[A38] MP_MISMATCH", "[A38] MP_UPDATE_RETRY",
        "[A38] MP_CARGO_MISMATCH", "[A38] MP_CARGO_REPROJECT", "Error executing Lua script",
        "LUA_ERRRUN", "Ref was not function", "[A38] BOARD_ERROR", "[A38] AW_ERROR")


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def freeport():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def load_kit(path, case):
    with zipfile.ZipFile(path) as z:
        lua, lib = z.read("crew.lua"), z.read("CabinLabCrew.dll")
        launcher = z.read("start.ps1").decode("utf-8-sig")
        hashes = [hashlib.sha256(blob).hexdigest() for blob in (lua, lib)]
        require(all(h in launcher for h in hashes), "kit hashes differ from launcher")
        if case in ("awake","ecosystem"):
            require(b"function Deck.awake(" in lua and b"AwakeSwallow" in lib, "expected --awake kit")
    preamble = ("local mpMode,mpAddress,mpBuild='steam','','" + "-".join(h[:12] for h in hashes) + "'\n").encode()
    source = {"delivery":"delivery.lua", "aircase":"aircase.lua", "late":"late.lua", "capacity":"capacity.lua", "spills":"../spills.lua", "boarding":"../boarding.lua",
              "events":"../events.lua", "rails":"../rails.lua", "bank":"../passengers.lua", "layers":"../layers.lua", "flight":"../flight.lua",
              "basin":"../flight.lua", "gust":"../turbulence.lua", "awake":"../awake.lua", "ecosystem":"../awake.lua"}.get(case, "concurrent.lua")
    probe = (HERE / source).read_text('utf-8-sig').replace('@@CASE@@', case)
    if case == "events":
        # This build releases existing luggage. Board the passengers first.
        probe = (HERE / "../boarding.lua").read_text("utf-8-sig") + "\n" + probe
    return preamble + lua + b'\n' + probe.encode() + b'\n', lib


class Copy:
    child = None
    previous = None
    text = ""

    def __init__(self, side, label):
        self.side = side
        b = self.bin = ROOT / side / "lab/TrashJet/Binaries/Win64"
        self.exe = b / "TrashJet-Win64-Shipping.exe"
        require(b.resolve() == b, "bad isolated game path")
        for p in psutil.process_iter(["exe"]):
            require(not p.info["exe"] or Path(p.info["exe"]) != self.exe, f"{side} copy busy")
        for f, d in HASHES.items():
            with (b / f).open("rb") as stream:
                require(hashlib.file_digest(stream, "sha256").hexdigest() == d, f"unexpected {side} {f}")
        self.profile = ROOT / side / "queue-profile"
        require(self.profile.resolve() == self.profile and self.profile.is_dir(), "bad isolated profile")
        self.log = b / 'ue4ss/UE4SS.log'
        self.mods = b / 'ue4ss/Mods/mods.txt'
        self.script = b / 'ue4ss/Mods/DeckProbe/Scripts/main.lua'
        self.lib = b / 'CabinLabCrew.dll'
        self.files = (self.log, self.mods, self.script, self.lib)
        require(all(p.is_file() and p.resolve() == p and p.stat().st_nlink == 1 for p in self.files), "non-isolated fixture")
        require(self.mods.read_text().strip() == "DeckProbe : 0", "fixture mod enabled")
        self.archive = ROOT / 'logs' / f'cargo-{label}-{side}.log'
        require(not self.archive.exists() and self.archive.resolve()==self.archive, f"choose a new label: {label}")

    def start(self, body, lib, hostport):
        url = ("'/Game/TJ/Maps/L_Game'),true,'listen?friends'" if self.side == "host" else
               f"'127.0.0.1:{hostport}'),true,''")
        trigger = (
            "local function farqaEnter()\n"
            " local w=get('World')\n"
            " if name(w)=='L_Menu' then gs:OpenLevel(w,FName(" + url + ")\n"
            " else later(200,farqaEnter)end\n"
            "end\nlater(1100,farqaEnter)\n"
        )
        flags = ['-CabinLabCrew=LAN','-nosteam','-NoEOS','-NoOnlineSubsystem','-NoSound','-unattended',
                 '-NoCrashDialog','-NoSend','-NoAnalytics','-NoScreenMessages',
                 '-ini:Engine:[OnlineSubsystem]:DefaultPlatformService=Null','-nullrhi','-multiprocess',
                 '-NoSplash','-NoLoadingScreen','-NoMessaging','-NoLiveCoding','-NoXGE','-NoVoice',
                 '-ini:Engine:[Voice]:bEnabled=false','-ini:Engine:[OnlineSubsystem]:bHasVoiceEnabled=false',
                 '-MULTIHOME=127.0.0.1','-NoSteamNetDriver','-NoSteamSockets',
                 '-UserDir='+str(self.profile),'-ExecCmds=t.MaxFPS 45',
                 '-port='+str(hostport if self.side == 'host' else freeport())]
        self.previous = {p:p.read_bytes() for p in self.files}
        self.lib.write_bytes(lib)
        self.script.write_bytes(body.replace(b"@@SIDE@@", self.side.encode()) + trigger.encode())
        self.log.write_bytes(b'')
        self.mods.write_text('DeckProbe : 1\n', 'ascii')
        self.child = sp.Popen([str(self.exe), *flags], cwd=self.bin,
                              creationflags=sp.CREATE_NO_WINDOW | sp.BELOW_NORMAL_PRIORITY_CLASS,
                              stdin=sp.DEVNULL,stdout=sp.DEVNULL,stderr=sp.DEVNULL)
        self.proc = psutil.Process(self.child.pid)

    def refresh(self):
        if not self.child:
            return
        require(self.child.poll() is None, f"{self.side} copy exited")
        connections=getattr(self.proc,"net_connections",None) or self.proc.connections
        for conn in connections(kind="inet"):
            for addr in (conn.laddr,conn.raddr):
                require(not addr or addr.ip in ("127.0.0.1","::1","::ffff:127.0.0.1"),f"{self.side} non-local address")
        self.text = self.log.read_text('utf-8','replace')
        for reason in STOP:
            if reason in self.text:
                raise RuntimeError(f"{self.side} {reason}: "+self.text.split(reason,1)[1].split('\n',1)[0][:400])

    def close(self):
        if not self.previous:
            return
        if self.child and self.child.poll() is None:
            self.child.terminate()
            try:
                self.child.wait(timeout=6)
            except sp.TimeoutExpired:
                self.child.kill()
                self.child.wait(timeout=4)
        try:
            self.text = self.log.read_text("utf8","replace")
            lines = [line for line in self.text.splitlines() if any(
                kw in line for kw in ("[A38]", "Error", "main.lua:", "LUA_ERRRUN", "Ref was not function"))]
            with self.archive.open('x', encoding='utf8') as f:
                f.write('\n'.join(lines)+'\n')
        finally:
            for p,data in self.previous.items():
                p.write_bytes(data)
            require(all(p.read_bytes()==data for p,data in self.previous.items()), "restore mismatch")
        print(f'{self.side} log: {self.archive}',flush=True)
        for line in lines:
            if any(word in line for word in ('FIXED_PASS','FIXED_FAIL','FIXED_TURN','FIXED_DONE','MP_ERROR','JOIN_DONE','JOIN_FAIL','GRID_END')):
                print(line.split('[A38] ')[-1][:260],flush=True)


def verify(logs, case):
    both = {}
    submitted, received = [], []
    timestamps = {}
    for side, text in logs.items():
        events = [x.split('[A38] ',1)[-1].split() for x in text.splitlines() if '[A38] FIXED_' in x]
        passes = tuple(e[2] for e in events if e[0]=='FIXED_PASS')
        require(passes==CASES[case],f"{side} incomplete {passes}")
        require("[A38] FIXED_DONE " + side + " " + case in text, f'{side} missing completion')
        acts = tuple(e[2] for e in events if e[0]=='FIXED_PRESS')
        requested = tuple(tag for tag in CASES[case] if side == 'guest' or tag in ('parallel','race'))
        require(acts==requested, f"{side} incorrect submission list {acts}")
        submitted.extend(e[1:6] for e in events if e[0]=='FIXED_PRESS')
        if side=='host':
            for e in events:
                if e[0]=='FIXED_ARRIVE':
                    received.append(e[1:6])
                    timestamps.setdefault(e[2],[]).append(float(e[6]))
        if 'bike' in passes and side=='guest':
            require(any(e[0]=='FIXED_TURN' and e[4]=='false' for e in events), "turn outside stow")
        obs = {(e[2],e[3]):e[4:] for e in events if e[0]=='FIXED_OBS'}
        for tag in passes:
            require(any(k[0]==tag for k in obs), f"{side} no observations for {tag}")
        if 'rotate' in passes:
            rotated=obs[('rotate','159')]
            require(rotated[2]=='19.41' and rotated[-1]=='true',f"{side} orientation mismatch {rotated}")
        both[side]=obs
    require(sorted(submitted)==sorted(received), f"native requests changed or lost: {submitted} vs {received}")
    for tag in ('parallel','race'):
        if tag in CASES[case]:
            times=timestamps[tag]
            require(len(times)==2 and max(times)-min(times)<.12,f"{tag} requests not concurrent: {times}")
            print(f'{tag} native arrivals {max(times)-min(times):.4f}s apart',flush=True)
    require(both['host'].keys()==both['guest'].keys(),'different item lists')
    for key,row in both['host'].items():
        peer=both['guest'][key]
        if row[0]=='hand':
            require(row==peer,f"holders differ {key}: {row}, {peer}")
            continue
        require(row[:2]==peer[:2] and row[-1]==peer[-1],f"tie or rotation mismatch {key}: {row}, {peer}")
        for i,field in enumerate(('actor','web','extents'),3):
            a,b = (tuple(map(float,x[i].split(','))) for x in (row,peer))
            require(math.dist(a,b)<.5, f'{key} {field} position mismatch {a} vs {b}')
    print(f'PASS {case}: {len(both["host"])} matching item readbacks across both copies',flush=True)


def verify_late(logs,last):
    require('[A38] JOIN_READY both_stowed' in logs['host'], 'host did not preload both items')
    require('[A38] MP_JOIN ' in logs['host'] and '[A38] MP_CLIENT ' in logs['guest'], 'session failed to handshake')
    before,late=logs['host'].split('[A38] JOIN_READY both_stowed',1)
    require('[A38] MP_JOIN ' not in before and '[A38] MP_JOIN ' in late,'guest already present')
    ref={}
    submitted=[]
    received=[]
    for side,text in logs.items():
        require('[A38] JOIN_DONE '+side in text and '[A38] JOIN_FAIL' not in text,'incomplete '+side)
        events=[x.split('[A38] ',1)[1].split() for x in text.splitlines() if '[A38] JOIN_' in x]
        data={(e[2],e[3]):e[4:] for e in events if e[0]=='JOIN_OBS'}
        ids={}
        for i in ('44',last):
            phases=['arrival','restored']
            if side=='host': phases+=['before']
            if i=='44': phases+=['held']
            for phase in phases:
                row=data[(phase,i)]
                actor,kind,seed,lot,mask,actual,v,w,e,turned=row
                require(ids.setdefault(i,actor)==actor, f'{side} case changed in slot {i}')
                require([kind,seed,lot]==['20','181','50'] and actual==i, f'{side} wrong identity or cell {row}')
                prior=ref.setdefault(i,row)
                require(prior[4:6]==row[4:6] and prior[-1]==turned,f'{side} {phase} changed tie {row}')
                for index,label in ((6,'actor'),(7,'web'),(8,'extents')):
                    a,b=(tuple(map(float,r[index].split(','))) for r in (row,prior))
                    require(math.dist(a,b)<.5,f'{side} {phase} {label} drift: {a} vs {b}')
        require(ids['44']!=ids[last], 'collapsed identical items')
        held=[e[2:] for e in events if e[0]=='JOIN_HELD']
        require(held==[[ids[last],ids[last],'0','false']],f'{side} wrong actor in hand {held}')
        aims=[e for e in events if e[0]=='JOIN_AIM']
        require([(e[2],e[5]) for e in aims]==([('44','0'),(last,'0')] if side=='host' else [(last,'2'),(last,'0')]),f'{side} actions {aims}')
        for e in aims:
            require(e[3]==ids[e[2]] and e[6]=='LMB',f'{side} reticle {e}')
            submitted.append((side,ref[e[2]][0],e[4],e[5]))
        if side=='host': received=[tuple(e[1:]) for e in events if e[0]=='JOIN_RX']
    require(received==submitted,f'host did not receive original item and reticle: {received} vs {submitted}')
    print(f'PASS late join: slots 44 and {last}, guest took and replaced the same item; actor and web bounds agree.', flush=True)



def verify_layers(logs):
    host, guest = logs['host'], logs['guest']

    def rows(log, key):
        marker = '[A38] LAYER_' + key + ' '
        return [line.split(marker,1)[1].split() for line in log.splitlines() if marker in line]

    def xyz(value):
        return tuple(map(float, value.split(',')))

    steps = {int(v[0]): v[1:] for v in rows(host, 'STEP')}
    people = {(int(v[0]), int(v[1])): v[2:] for v in rows(host, 'PAX')}
    require(steps[2][0]=='16', 'flight did not draw flooding')
    for i in (1,2):
        v = people[2,i]
        x,y,z = xyz(v[1])
        require(math.hypot(x-690, y-60)<300 and abs(z-(318 if i==1 else 542))<10,
                f'passenger {i} outside flood test area')
        require(float(people[1,i][3])==0 and (float(v[3])>0)==(i==1), 'incorrect passenger reaction')

    for i in (3,4,5,6,7,8):
        require(steps[i][3]=='1' and abs(xyz(steps[i][1])[2]-(542 if i<6 else 318))<5,
                'expected extinguisher held on the intended floor')
    levels = [float(steps[i][4]) for i in range(3,9)]
    require(levels[0]<=levels[1]<=levels[2] and 0<levels[-1]<levels[3]-.25,
            f'wrong fire response {levels}')
    remote = [float(level) for _, level, at in rows(guest,'REMOTE') if math.dist(xyz(at),(22,-55,252))<1]
    require(remote and max(remote)>=levels[2]-.025 and min(remote)<levels[-1]+.06,
            f'peer fire did not follow host {remote}')
    require(xyz(steps[10][1])[0]>-395 and abs(xyz(steps[10][1])[2]-152)<5 and
            float(steps[11][5])==0 and steps[11][3]=='1', 'slipped under a solid floor or missed the puddle')
    require(float(steps[13][5])>0 and steps[13][3]=='-1', 'same-floor slip was not observed')
    for i, floor, seat, approach in ((3,250,(550,-145,311),630),(4,474,(335,-135,535),420)):
        states = [people[k,i] for k in range(14,35)]
        require(states[0][0]=='4' and states[-1][0]=='3' and
                all(floor<xyz(v[1])[2]<floor+148 for v in states), 'passenger changed floors')
        require(float(states[1][2])<1 and math.dist(xyz(states[0][1]),xyz(states[1][1]))>1,
                'stuck recovery was not observed')
        require(any(v[0]=='5' and len(v)>6 and v[6].startswith(f'/{approach}.0') for v in states)
                and math.dist(xyz(states[-1][1]),seat)<1, 'return did not reach assigned seat')
    print('PASS layers: flood, spray and replication, slip, two recoveries and seated returns')


def verify_events(logs):
    def xyz(point):
        return tuple(map(float, point.split(',')))

    results = {}
    for side,text in logs.items():
        lines = [row.split('[A38] EVENT_',1)[1].split()
                 for row in text.splitlines() if '[A38] EVENT_' in row]
        def records(tag):
            return [row[2:] for row in lines if row[:2]==[tag,side]]
        if side=='host':
            draws = [row[1:] for row in lines if row[0]=='LAST']
            require(draws==[['16','16'],['1','1'],['7','7']],f'event did not trigger {draws}')
        crew = records('CREW')
        require(len(crew)==1 and crew[0][1]=='false' and 250<xyz(crew[0][0])[2]<474, f'{side} lost crew')
        hazards = records('HAZ')
        visible = {row[3]:xyz(row[2]) for row in records('VIEW')}
        water,fire = [],[]
        for kind,at,sphere,actor,*_ in hazards:
            point = xyz(at)
            require(math.dist(point,xyz(sphere))<.1 and math.dist(point,visible[actor])<2,
                    f'{side} misplaced volume or mesh {at}')
            (water if kind=='3' else fire).append(point)
        require(len(water)==3 and all(z==251 for x,y,z in water), f'{side} flood {water}')
        require(fire and fire[0][2] in (86,252) and all(p[2]==fire[0][2] for p in fire),
                f'{side} fire or spread changed decks {fire}')
        bags = records('BAG')
        settled = {row[3]:xyz(row[1]) for row in records('LATER')}
        require(len(bags) in (2,3) and len(settled)==len(bags), f'{side} missing bag')
        for kind,at,mesh,actor,seed,elapsed,old in bags:
            lo,hi = (474,686) if xyz(old)[2]>=474 else (250,462)
            require(lo-2<=xyz(at)[2]<hi and lo-2<=settled[actor][2]<hi
                    and xyz(old)[2]-settled[actor][2]>35,
                    f'{side} falling bag {old} -> {at} -> {settled[actor]}')
        fog = records('FOG')
        require(len(fog)==11 and all(xyz(pt)[2]==406 and shown=='true' for _,pt,shown,scale in fog),
                f'{side} missing aircraft smoke {fog}')
        results[side] = (water, fire, sorted((r[0],r[4]) for r in bags))
    host,guest=results['host'], results['guest']
    require(host[2]==guest[2], 'replicated bag kinds/seeds disagree')
    for expected, actual in zip(host[:2],guest[:2]):
        require(len(expected)==len(actual) and all(min(math.dist(a,b) for b in actual)<.1 for a in expected),
                f'replication mismatch {expected} {actual}')
    print(f'PASS events: 3 puddles, {len(host[1])} fire(s), {len(host[2])} bags, 11 smoke volumes')


def verify_spills(logs):
    require('[A38] SPILL_DONE host 0 4' in logs['host'], 'expected four mop credits and no spill left')
    require('[A38] SPILL_DONE guest 0' in logs['guest'], 'guest still has a spill')
    def xyz(v):
        return tuple(map(float,v.split(',')))
    points = {}
    for side, text in logs.items():
        rows = [s.split('[A38] SPILL ',1)[1].split() for s in text.splitlines() if '[A38] SPILL ' in s]
        require(len(rows)==4, f'{side} unexpected spill count {rows}')
        for who,kind,at,sphere,visual in rows:
            v = xyz(at)
            require(who==side and math.dist(v,xyz(sphere))<.1 and math.dist(v,xyz(visual))<2,
                    f'{side} misaligned collision or mesh {at} {sphere} {visual}')
            points[side,kind,v[2]] = v
        for k,expected in [('6',(-541,215,251)),('4',(620,-70,251)),('4',(405,-70,475))]:
            require(math.dist(points[side,k,expected[2]],expected)<.1, f'{side} incorrect source {expected}')
        puddle = points[side,'3',251]
        require(math.dist(puddle,points[side,'6',251])<250, f'{side} distant spread {puddle}')
    require(math.dist(points['host','3',251],points['guest','3',251])<.1, 'water spread was not replicated')
    print('PASS spills: both decks, lavatory, water propagation, four mop credits and peer cleanup')


def verify_gust(logs):
    from math import sin
    require('[A38] GUST_PEER ' in logs['guest'], 'missing replicated turbulence')
    frames=[list(map(float,line.split('[A38] GUST_FRAME ',1)[1].split()))
            for line in logs['host'].splitlines() if '[A38] GUST_FRAME ' in line]
    require(len(frames)>30,'missing gust samples')
    # Remove pilot response from the measured angles, then compare to
    # the original waves at the actual simulation time (before the jolt).
    samples=0
    for a,b in zip(frames,frames[1:]):
        t,age,dt,turb,r,p,rr,pr=b[:8]
        if not .1<age<1.32 or dt<=0 or abs(t-a[0]-dt)>.00005:
            continue
        roll=30*sin(3.1*t+.4)+21*sin(5.3*t+2)+22*(.6*sin(1.9*t+1.3)+sin(.7*t))
        pitch=13*sin(2.7*t+1.1)+7.8*sin(4.9*t)+10*(.5*sin(1.3*t)+sin(.5*t+2))
        require(abs((r-a[4])/dt-rr-.8*turb*roll*.45)<.01,'gust roll mismatch')
        require(abs((p-a[5])/dt-pr-.8*turb*pitch*.65)<.01,'gust pitch mismatch')
        samples+=1
    require(samples>=10,'not enough uncontaminated samples')
    pocket=max(frames,key=lambda row:row[11])
    power=pocket[10]
    require(power>0 and abs(pocket[11]/power-49)<.02,'air pocket not at 70%')
    require(abs(pocket[12]-(1.25+.6*power)*.7)<.001,'pocket load mismatch')
    require(frames[-1][11:13]==[0,0],'pocket did not recover')
    regular=next((b[13]-a[13] for a,b in zip(frames,frames[1:]) if b[14]!=a[14]),0)
    require(min(abs(regular-v) for v in (.24,.4))<.001,'regular jolt severity changed')
    # A saturated acceleration jolt may follow the initial pocket shake.
    # Validate it too when it occurs, keeping its native trigger optional.
    expected=[regular,.3]
    expected.extend(b[13]-a[13] for a,b in zip(frames,frames[1:])
                    if a[11]>0 and b[11]>0 and b[13]>a[13])
    expected.append(.3+.25*power)
    for side,log in logs.items():
        marker=f'[A38] GUST_SHAKE {side} '
        shakes=iter(float(line.split(marker,1)[1]) for line in log.splitlines() if marker in line)
        for level in expected:
            require(any(abs(v-level*.7)<.001 for v in shakes),f'{side}: missing shake {level*.7}')
    print(f'PASS gust: {samples} wave samples, drop {pocket[11]/power:.2f} per unit, load and both cameras')


def verify_delivery(logs):
    host,guest=logs['host'],logs['guest']
    require('[A38] SHIP_LOAD 9 9 ' in host and '[A38] SHIP_FULL 8 ' in host,'real gate or bags missing')
    require('[A38] SHIP_GUEST_DOOR ' in host and '[A38] SHIP_RAMP_END ' in guest and
            '[A38] SHIP_CLIENT_BOUND ' in guest and '[A38] SHIP_PEER 8 ' in host,'guest cargo transfer')
    require(re.search(r'\[A38\] SHIP_STOWED 8 [1-9]\d* [1-9]\d* \d+ \d+ 9 9 ',host),'gate count')
    require('[A38] BILL_LEG 22 3 ' in host,'missing cruise')
    totals=[]
    for side,log in logs.items():
        rows=re.findall(r'\[A38\] BILL \d+ (-?\d+) ([^\r\n]+)',log)
        require(any(int(v)>0 and '托运行李' in text and '9 / 9' in text for v,text in rows),side+' checked bags')
        require(any(int(v)>0 and '票款' in text and '9 / 9' in text for v,text in rows),side+' passenger fares')
        total=sum(int(v) for v,_ in rows)
        require(re.search(rf'\[A38\] BILL_SUM [^\r\n]+ {total} {total} ',log),side+' ledger mismatch')
        require(re.search(r'\[A38\] BILL_TURN 0 (1|nil) 2 0 0 false ',log),side+' next day cleanup')
        totals.append(rows)
    require(totals[0]==totals[1],'different ledgers')
    print('PASS native arrival, nine passengers and nine checked bags, identical ledgers and day two cleanup')


def verify_flight(logs, copilot):
    # The pedestal moved with the 05 cockpit. Check both its absolute
    # placement from the frozen hull and the ball relative to its mount.
    import json
    signature=re.search(r'\[A38\] MP_HOST A380/N3/([a-f0-9]+)/',logs['host'])
    layouts={'8a4cf80552e8':'01','cd0b935328ca':'02','19e6344ce10b':'05','15b130d348e5':'06','dd37f5c5c3da':'07'}
    require(signature and signature[1] in layouts,'unrecognized layout in flight log')
    snapshot=HERE.parents[1]/'layouts'/(layouts[signature[1]]+'.json')
    mount_x=json.loads(snapshot.read_text('utf-8'))['hull']['len']*.414-1153
    for side,log in logs.items():
        require('[A38] DECK_ERROR' not in log, f'{side}: flight deck error')
        if copilot:
            require(f'[A38] DECK_ACK {side} 2 2700' in log,f'{side}: copilot edit not replicated')
            require(f'[A38] WHEEL_ACK {side} 4 2700 215' in log,f'{side}: addressed SPD detent lost or edited ALT')
        panels=[line.split('[A38] PANEL_CHECK ',1)[1].split() for line in log.splitlines()
                if '[A38] PANEL_CHECK ' in line]
        require(len(panels)>5 and '[A38] INSTRUMENTS_ERROR' not in log,f'{side}: no working panel')
        require(any(r[1]=='true' and float(r[4])>1000 for r in panels),f'{side}: no native AP indication')
        require(any(r[1:4]==['false','true','true'] and 0<float(r[4])<770 for r in panels),
                f'{side}: missing final configuration')
        checks = [line.split('[A38] ATTITUDE_CHECK ',1)[1].split() for line in log.splitlines()
                  if '[A38] ATTITUDE_CHECK ' in line]
        require(len(checks)>5, f'{side}: no in-flight attitude samples')
        for row in checks:
            require(len(row)==11 and row[6]=='true', f'{side}: missing attitude display {row}')
            ball = tuple(map(float, row[1].split(',')))
            panel = tuple(map(float, row[4].split(',')))
            delta = tuple(a-b for a,b in zip(ball,panel))
            require(math.dist(panel,(mount_x,0,250))<.1 and math.dist(delta,(1256.05,-76.5,114.26))<5,
                    f'{side}: attitude display off panel {row}')
    contact = re.search(r'\[A38\] LANDING (着陆 [^\r\n]*?) 落点 ', logs['host'])
    require(contact and '[A38] DECK_TOUCH guest ' + contact[1] in logs['guest'],
            'landing report missing or different on copilot display')

    def rows(side, stage):
        return [v for line in logs[side].splitlines() if '[A38] FLT ' in line
                if (v:=line.split('[A38] FLT ',1)[1].split())[0]==stage]

    def gain(stage, ap):
        actual = expected = 0.
        samples = rows('host',stage)
        for p,q in zip(samples, samples[1:]):
            dt=float(q[1])-float(p[1])
            if p[12]!=ap or q[12]!=ap or not 0 < dt < .2:
                continue
            bank=(float(p[6])+float(q[6]))*.5
            if bank<8: continue
            speed=(float(p[5])+float(q[5]))*.5
            actual+=(float(q[8])-float(p[8])+180)%360-180
            expected+=math.degrees(9.81*math.tan(math.radians(bank))*dt/speed)
        require(expected>.8, f'missing flight samples in stage {stage}')
        return actual/expected

    manual,auto=gain('1','false'),gain('3','true')
    print(f'Flight gains from bank and heading: manual {manual:.3f} AP {auto:.3f}')
    require(max(abs(g-1.75) for g in (manual,auto))<.10, 'flight gain outside tolerance')
    hand=rows('host','1')
    peak_roll=max(float(r[6]) for r in hand)
    peak_pitch=max(float(r[7]) for r in hand)
    require(28<peak_roll<41 and 6<peak_pitch<11 and float(hand[-1][6])<12,
            f'unexpected response to pilot input: {peak_roll}, {peak_pitch}')
    require('[A38] FLT_SETUP 6 ' in logs['host'],'missing High Alps scene')
    peer=rows('guest','peer')
    if copilot:
        require('[A38] AUTO_LIMIT ' in logs['host'], 'missing native AUTO boundary check')
        require(any(r[12]=='true' and 1000 < -float(r[2]) < 1225 for r in peer),
                'copilot never received AUTO inside 9 km')
    require(any(r[12]=='true' and abs(float(r[6]))>6 for r in peer), 'no peer AP turn')
    require(any(r[12]=='false' and float(r[6])>12 for r in peer), 'no peer manual turn')
    touchdown,=rows('host','contact')
    airborne=[r for r in rows('host','4') if r[13]=='true']
    require(airborne and -4.5<float(airborne[-1][9])<0, 'excessive or missing descent')
    x,y=map(float,touchdown[2:4])
    require(0<x<187 and abs(y)<20 and touchdown[13:15]==['false','false']
            and float(touchdown[15])>=99, f'bad short-field touchdown {touchdown}')
    require(abs(float(peer[-1][2])-x)<55 and peer[-1][13:15]==['false','false'], 'peer touchdown')
    print(f'PASS flight: short-field contact {x:.1f} m from threshold, offset {y:.1f} m')


def main():
    global ROOT
    require(len(sys.argv) in (4,5), __doc__)
    ROOT = Path(sys.argv[1]).absolute()
    require(ROOT.resolve() == ROOT and (ROOT/'logs').is_dir(), "need a prepared isolated QA directory")
    label, kit = sys.argv[2:4]
    case = sys.argv[4] if len(sys.argv) == 5 else 'all'
    require(re.fullmatch('[A-Za-z0-9_-]{1,60}',label) and case in CASES, __doc__)
    body,lib=load_kit(kit,case)
    if case in ('capacity','late'):
        # Use the authored layout signature, independent of the table being checked.
        mixed=b'["signature"]="dd37f5c5c3da"' in body
        dual=b'["signature"]="15b130d348e5"' in body
    host = Copy('host',label)
    guest = None if case in ('bank','capacity') else Copy('guest',label)
    try:
        port=freeport()
        host.start(body,lib,port)
        ready='[A38] JOIN_READY both_stowed' if case=='late' else '[A38] MP_HOST '
        done='[A38] JOIN_DONE ' if case=='late' else '[A38] FIXED_DONE '
        if case=='delivery':
            done='[A38] TEST_DONE'
        if case=='aircase':
            done='[A38] ULD_END'
        if case=='boarding':
            done='[A38] BOARD_DONE '
        if case in ('awake','ecosystem'):
            done='[A38] AW_DONE '
        if case in ('flight','basin'):
            done='[A38] FLT_END '
        if case=='rails':
            done='[A38] RAIL_DONE '
        if case=='gust':
            done='[A38] GUST_DONE '
        if case=='spills':
            done='[A38] SPILL_DONE '
        if case=='layers':
            done='[A38] LAYER_DONE '
        if case=='events':
            done='[A38] EVENT_DONE '
        start=time.monotonic()
        timeout=360 if case=='delivery' else 110 if case in ('capacity','bank','basin','events','ecosystem') else 62
        while time.monotonic()-start<timeout:
            host.refresh()
            if guest is None:
                if ('[A38] BANK_RESULT ' if case=='bank' else '[A38] CARGO_END') in host.text:
                    break
            else:
                if not guest.child and ready in host.text:
                    guest.start(body,lib,port)
                guest.refresh()
                if all(done in p.text for p in (host,guest)):
                    break
            time.sleep(.12)
        else:
            raise RuntimeError("isolated run timed out")
    finally:
        try:
            if guest is not None:
                guest.close()
        finally:
            host.close()
    if case=='bank':
        match=re.search(r'\[A38\] BANK_RESULT (\d+) (\d+) (\d+) false 3',host.text)
        require(match,'flight did not survive the manoeuvre')
        aboard,thrown,returned=map(int,match.groups())
        require(aboard>0 and thrown>0 and returned==aboard,'no throw or missing passengers')
        require('[A38] BANK_LOST' not in host.text,'wrong deck, seat or loss')
        print(f'PASS {aboard} real passengers returned to their seats after {thrown} ejections')
        return
    if guest is None:
        expected = '92 92 92 4 92' if mixed else '88 88 88 0 88' if dual else '60 60 60 16 60'
        require('[A38] GRID_END '+expected in host.text,'unexpected slot, item or web count')
        print('PASS cargo slots, original items, cells, shelf cells, webs:',expected)
        return
    logs={p.side:p.text for p in (host,guest)}
    if case=='delivery':
        verify_delivery(logs)
    elif case=='aircase':
        pad=re.search(r'\[A38\] ULD_PAD ([-\d.,]+) -1 0',host.text)
        require(pad and math.dist(tuple(map(float,pad[1].split(','))),(1550,-850,-98.5))<1,'supply pad')
        for expected in ('ULD_RESTOCK true 2 ',
                         'ULD_DROP 1 true','ULD_FULL 8 false','ULD_FIXED 12,13,34,35 0 0 8 9',
                         'ULD_AFTER 7 - true true','ULD_EMPTY 8 8 0 true','ULD_REJECT 2 true true','ULD_OFF true true 1'):
            require('[A38] '+expected in host.text, 'missing '+expected)
        for side,log in logs.items():
            require('[A38] ULD_TRAIN true true ' in log, f'{side} two trailer bed positions differ')
            rows=[line.split('[A38] ULD_STATE ',1)[1].split() for line in log.splitlines()
                  if '[A38] ULD_STATE ' in line]
            fixed=[i for i,row in enumerate(rows) if row[1:5]==['2','8','8','8'] and
                   row[-3:]==['4','0','1'] and math.dist(tuple(map(float,row[5].split(','))),(193,105,148.6))<1]
            require(fixed and any(r[1:5]==['2','7','7','7'] and r[-3:]==['0','0','0']
                                  for r in rows[fixed[-1]+1:]), f'{side} positions, visibility or unpack failed')
        print('PASS aircase: restock, drop, eight pockets, ninth refused, carry, four cells, peer sync, unload and twin trailers')
    elif case=='rails':
        for side,log in logs.items():
            require('[A38] RAIL_DONE '+side+' 5' in log, f'{side} ladder endpoints')
        require('[A38] RQ GUEST_BACK' in host.text, 'host missed guest return')
        print('PASS guest roof hatch and host wing ladder, up and down via stock gamepad axes')
    elif case=='ecosystem':
        require('[A38] AW_HIT snare ' in host.text and '[A38] AW_HIT ' not in guest.text,
                'expected host-only snare')
        contacts, outcomes = [], []
        for side,log in logs.items():
            for stage in ('AW_MEAL', 'AW_GRIP', 'AW_CRASH', 'AW_DONE'):
                require('[A38] '+stage+' '+side+' ' in log, f'{side} missing {stage}')
            require('[A38] AW_CRASH '+side+' snare' in log, 'missing replicated capture')
            row=log.split('[A38] AW_DONE '+side+' ',1)[1].splitlines()[0]
            require('飞机被裂隙巨手抓住了' in row and int(row.split()[0])<0, 'missing game result')
            outcomes.append(row)
            grip=log.split('[A38] AW_GRIP '+side+' ',1)[1].splitlines()[0].split()
            contacts.append(tuple(map(float,grip[1:4])))
        require(math.dist(*contacts)<1 and outcomes[0]==outcomes[1], 'different targets or results')
        print('PASS ecosystem: same meal, hidden prey, grip position and stock settlement')
    elif case=='awake':
        require('[A38] AW_THROAT ' in host.text and '[A38] AW_HIT swallow ' in host.text,
                'expected a real throat crossing before the crash')
        require('[A38] AW_HIT ' not in guest.text, 'guest applied a collision')
        outcomes = []
        for side,log in logs.items():
            require('[A38] AW_DONE '+side in log, 'incomplete flight check')
            require('[A38] AW_VIEW '+side+' 82373 1 ' in log, 'missing local chase')
            require('[A38] AW_CRASH '+side+' swallow' in log, 'missing replicated crash')
            row=log.split('[A38] AW_DONE '+side+' ',1)[1].splitlines()[0]
            require('飞机被苏醒的星球吞噬了' in row and int(row.split()[0])<0, 'missing game result')
            outcomes.append(row)
        require(outcomes[0]==outcomes[1], 'flight outcomes differ')
        print('PASS awake: same active crater, swallow and settlement on both peers')
    elif case=='boarding':
        require('[A38] BOARD_MANUAL 2' in host.text, 'manual check after stop failed')
        require(len(set(re.findall(r'\[A38\] REG_ROUTE (\d+) ',host.text)))==9, 'seat mismatch')
        for side,log in logs.items():
            require('[A38] BOARD_DONE '+side+' 9' in log, 'missing replicated gate completion')
        print('PASS boarding: remote start/stop, manual admission, remote resume, 9 unique seats')
    elif case=='gust':
        verify_gust(logs)
    elif case in ('flight','basin'):
        if case=='basin':
            require('[A38] FLT_IN ' in host.text and '[A38] FLT_OUT ' in host.text, 'missing orbit')
            rollout=host.text.split('[A38] FLT_OUT ',1)[1].splitlines()[0].split()
            require(715<float(rollout[4])<725 and float(rollout[1])>600,
                    f'unexpected two-turn rollout {rollout}')
        verify_flight(logs, case == 'flight')
    elif case=='layers':
        verify_layers(logs)
    elif case=='events':
        verify_events(logs)
    elif case=='spills':
        verify_spills(logs)
    elif case=='late':
        verify_late(logs,'92' if mixed else '88' if dual else '60')
    else:
        verify(logs,case)


if __name__=='__main__':
    main()
