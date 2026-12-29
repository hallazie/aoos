extends RefCounted

const INFANTRY = [preload("res://units/infantry/rifleman/rifleman.tscn"),preload("res://units/infantry/rifleman/rifleman_red.tscn")]
const FLIGHT = preload("res://units/helicopter.gd")
# A profile describes one squad. Factories may return any TacticalUnit subtype.
static func profiles():
    return [
        profile("突击",5,3,2.15,.53),
        profile("侦察",1,2,3.0,.65,1.5,"scout"),
        profile("医疗",1,2,2.1,.85,1.0,"medic"),
        profile("炊事",1,2,1.9,.95,1.0,"supply"),
        profile("机组",2,2,4.8,.85,1.25,"",true)
    ]

static func profile(title, groups, size, speed, interval, vision=1.0, skill="", air=false):
    var factory = func(side):
        var unit = FLIGHT.new() if air else INFANTRY[side].instantiate()
        unit.team = side
        return unit
    return {"title":title,"groups":groups,"size":size,"speed":speed,"interval":interval,
        "vision":vision,"skill":skill,"air":air,"factory":factory}
