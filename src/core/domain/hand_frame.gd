class_name HandFrame
extends RefCounted
## One poll of hand tracking data: at most one left and one right hand.
## A missing or untracked hand is represented by omitting it or setting tracked = false.

var timestamp_us: int = 0
var hands: Array[NormalizedHand] = []


func get_hand(hand_id: int) -> NormalizedHand:
	for hand in hands:
		if hand.hand_id == hand_id:
			return hand
	return null


func get_tracked_hand(hand_id: int) -> NormalizedHand:
	var hand := get_hand(hand_id)
	if hand != null and hand.tracked:
		return hand
	return null


func set_hand(hand: NormalizedHand) -> void:
	for i in range(hands.size()):
		if hands[i].hand_id == hand.hand_id:
			hands[i] = hand
			return
	hands.append(hand)


func get_tracked_hands() -> Array[NormalizedHand]:
	var result: Array[NormalizedHand] = []
	for hand in hands:
		if hand.tracked:
			result.append(hand)
	return result


func is_empty() -> bool:
	return get_tracked_hands().is_empty()
