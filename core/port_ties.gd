extends RefCounted

# Edges 0 and 1 join each port to Rada. Edge 2 retains the old ports' pact.
const FRIEND = 60
const COLD = 40
const SUPPORT = ["fund_harbor","fund_academy"]
const CAUSES = ["fund","trade","gift","mill","snub","share","pause","unpaid","fight","truce","team","split","mediate","priority"]
const PAIRS = ["Лина и Рада","Тео и Рада","Лина и Тео"]

static func score(x,i):
	return x.peace if i==2 else x.get("ties",[50,50])[i]

static func record(x,i):
	return x.get("stories",[{}, {}, {}])[i]

static func change(x,i,amount,why,t):
	if not x.has("ties"):
		x.ties = [50,50]
		x.stories = [{},{},{}]
	var old = score(x,i)
	var value = clampi(old+amount,0,100)
	if i==2: x.peace = value
	else: x.ties[i] = value
	x.stories[i] = {"why":why,"turn":t+1,"delta":value-old}

static func valid(x,turn):
	if not x.has("ties"): return not x.has("stories")
	if not x.ties is Array or x.ties.size()!=2: return false
	for n in x.ties:
		if not n is int or n<0 or n>100: return false
	if not x.get("stories") is Array or x.stories.size()!=3: return false
	for i in 3:
		var r = x.stories[i]
		if not r is Dictionary: return false
		if not r: continue
		if r.get("why") not in CAUSES: return false
		if (i==2)!=(r.why in ["fight","truce","team","split","mediate","priority"]): return false
		if not r.get("turn") is int or r.turn<1 or r.turn>turn: return false
		if not r.get("delta") is int or r.delta < -15 or r.delta>50: return false
		var before = score(x,i)-r.delta
		if before<0 or before>100: return false
	return true
