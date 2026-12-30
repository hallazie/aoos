extends RefCounted
## 根据选定的夺取、守住或全歼任务，结合区域归属、存活情况和时限判定胜负。

enum Goal { CAPTURE, HOLD, ELIMINATE }
enum Result { RUNNING, WON, LOST, DRAW }
var capture_region := 2
var home_region := 0
const RESULTS = ["行动继续", "任务成功", "任务失败", "双方覆灭"]
var goal := Goal.CAPTURE
var target := 2
var limit := 3
var result := Result.RUNNING

func select(index: int):
    goal = index
    target = home_region if goal == Goal.HOLD else capture_region

func check(alive: Array, owners: Array, hours: int, on_hour: bool):
    if alive[0] == 0:
        result = Result.DRAW if alive[1] == 0 else Result.LOST
    elif goal == Goal.ELIMINATE and alive[1] == 0:
        result = Result.WON
    elif on_hour:
        if goal == Goal.CAPTURE and owners[target] == 0:
            result = Result.WON
        elif goal == Goal.HOLD and owners[target] != 0:
            result = Result.LOST
        elif hours >= limit:
            result = Result.WON if goal == Goal.HOLD else Result.LOST
    return result != Result.RUNNING
