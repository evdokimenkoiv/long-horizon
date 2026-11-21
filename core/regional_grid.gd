extends RefCounted

# Dispatch whole units. Equal fractional remainders are resolved by region id.
static func split(units: int, weights: Array) -> Array:
	var shares = []
	var remainders = []
	var total = maxi(1,weights.reduce(func(a,b): return a+b,0))
	var left = units
	for weight in weights:
		var share = units * weight / total
		shares.append(share)
		remainders.append(units * weight % total)
		left -= share
	for i in range(left):
		var best = remainders.find(remainders.max())
		shares[best] += 1
		remainders[best] = -1
	return shares

static func dispatch(generation: Array, demand: Array) -> Dictionary:
	var surplus = []
	var deficit = []
	var local = []
	var supply = 0
	var need = 0
	for i in range(demand.size()):
		local.append(mini(generation[i],demand[i]))
		surplus.append(generation[i]-local[i])
		deficit.append(demand[i]-local[i])
		supply += surplus[i]
		need += deficit[i]
	# One unit out of every ten dispatched is lost. Idle reserves incur no loss.
	var delivery = mini(need,supply-supply/10)
	var loss = maxi(delivery-1,0)/9
	var received = split(delivery,deficit)
	var sent = split(delivery+loss,surplus)
	for i in range(local.size()): local[i] += received[i]
	return {"served":local,"received":received,"sent":sent,"loss":loss}

static func remaining(generation: Array, demand: Array, allocation: Dictionary) -> Array:
	var reserve = []
	for i in generation.size():
		reserve.append(generation[i]-mini(generation[i],demand[i])-allocation.sent[i])
	return reserve
