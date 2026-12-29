extends "res://battle/operation.gd"
const Park = preload("res://maps/industrial_park/layout.gd")

func _init():
    board = Regions.new(Park.new())

func profiles(side: int):
    return board.map.profiles(side)

func spawn(side: int, index: int) -> Vector3:
    return board.map.spawn(side,index)
