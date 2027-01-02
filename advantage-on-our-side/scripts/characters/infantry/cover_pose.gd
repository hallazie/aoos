extends RefCounted
## 根据掩体姿态修正人形骨骼的移动动画，使步兵能够隐蔽和探身射击。

static func apply(skeleton: Skeleton3D, crouch: float, lean: float, pitch: float, kneel: float):
    var hips := skeleton.find_bone("Hips")
    var head := skeleton.find_bone("Head")
    var pivot := skeleton.find_bone("AimPivot")
    var spine := skeleton.find_bone("Spine")
    var tilt := Quaternion(Vector3.BACK,lean*.41)
    var tuck := smoothstep(0.,1.,crouch)
    if kneel>0. or crouch>0.:
        var hip := skeleton.get_bone_pose_position(hips)
        var t := smoothstep(0.,1.,kneel) if kneel>0. else tuck
        hip.y = lerpf(hip.y,.449-.039*tuck if kneel>0. else .383,t)
        # 为头盔和横收的枪留出与路障之间的间隙。
        if kneel>0.:
            hip += skeleton.get_bone_pose_rotation(hips)*Vector3.BACK*.24*t
        skeleton.set_bone_pose_position(hips,hip)
        # 两段等长腿骨反解。右膝贴地，左脚前撑，抬起躯干时保持脚踝位置。
        for side in ["L","R"]:
            var thigh := skeleton.find_bone("Thigh"+side)
            var shin := skeleton.find_bone("Shin"+side)
            var foot := skeleton.find_bone("Foot"+side)
            var forward := -.275 if side=="L" else .274
            if kneel>0.: forward = -.34 if side=="L" else .33
            var ankle := lerpf(.079 if side=="R" else -.079,forward,t)
            var length_y := -skeleton.get_bone_rest(shin).origin.y - skeleton.get_bone_rest(foot).origin.y
            var drop := hip.y - (skeleton.get_bone_global_rest(hips).origin.y - length_y)
            var bend := acos(clampf(Vector2(drop,ankle).length()/length_y,0.,1.))
            var angle := atan2(-ankle,drop)
            skeleton.set_bone_pose_rotation(thigh,Quaternion(Vector3.RIGHT,angle+bend))
            skeleton.set_bone_pose_rotation(shin,Quaternion(Vector3.RIGHT,-2.*bend))
            skeleton.set_bone_pose_rotation(foot,Quaternion(Vector3.RIGHT,bend-angle))
        if kneel>0.:
            # 隐蔽时收下巴、向前折腰，枪横收胸前。抬身后恢复 Aim 和 Shoot 的枪线。
            var fold := Quaternion(Vector3.RIGHT,-1.45*tuck)
            skeleton.set_bone_pose_rotation(spine,skeleton.get_bone_pose_rotation(spine)*fold)
            skeleton.set_bone_pose_rotation(head,Quaternion(Vector3.RIGHT,.40*tuck)*skeleton.get_bone_pose_rotation(head))
            var held := Quaternion(Vector3.UP,1.10)*Quaternion(Vector3.RIGHT,.12)
            skeleton.set_bone_pose_rotation(pivot,fold.inverse()*skeleton.get_bone_pose_rotation(pivot).slerp(held,tuck))
        else:
            skeleton.set_bone_pose_rotation(head,skeleton.get_bone_pose_rotation(head).slerp(Quaternion.IDENTITY,t))
            skeleton.set_bone_pose_rotation(pivot,Quaternion(Vector3.UP,.46*t)*Quaternion(Vector3.RIGHT,lerpf(pitch,.21,t)))
    if lean!=0.:
        skeleton.set_bone_pose_rotation(spine,skeleton.get_bone_pose_rotation(spine)*tilt)
        skeleton.set_bone_pose_rotation(pivot,tilt.inverse()*skeleton.get_bone_pose_rotation(pivot))

# 横移时重心稍降，双脚交替抬起、侧踏，髋部始终朝向目标。
static func sidestep(skeleton: Skeleton3D,phase: float,weight: float):
    var hips := skeleton.find_bone("Hips")
    var hip := skeleton.get_bone_pose_position(hips)
    hip.y -= .05*weight
    skeleton.set_bone_pose_position(hips,hip)
    for side in ["L","R"]:
        var t := phase if side=="R" else phase+PI
        var lift := maxf(0.,cos(t))*.065
        var offset := sin(t)*.1+(.06 if side=="R" else -.06)
        var roll := atan2(offset,.65-lift)
        var bend := acos(clampf(Vector2(offset,.65-lift).length()/.7,0.,1.))
        var swing := Quaternion(Vector3.BACK,roll)
        var knee := Quaternion(Vector3.RIGHT,bend)
        for pair in [["Thigh",swing*knee],["Shin",knee.inverse()*knee.inverse()],["Foot",knee*swing.inverse()]]:
            var bone := skeleton.find_bone(pair[0]+side)
            skeleton.set_bone_pose_rotation(bone,skeleton.get_bone_pose_rotation(bone).slerp(pair[1],weight))

# 双膝交替外展前收，胸肩随支撑侧摆动，枪托和双手保持在同一持枪骨架上。
static func crawl(skeleton: Skeleton3D, amount: float, phase: float, yaw: float):
    var weight := smoothstep(0.,1.,amount)
    var stroke := sin(phase)
    var hips := skeleton.find_bone("Hips")
    var face := Quaternion(Vector3.UP,yaw)
    var hip := Vector3(.035*stroke,.185+.012*cos(2.*phase),.22)
    skeleton.set_bone_pose_position(hips,skeleton.get_bone_pose_position(hips).lerp(face*hip,weight))
    var rotations := {
        "Hips": face*Quaternion(Vector3.UP,.12*stroke),
        "Spine": Quaternion(Vector3.UP,-.20*stroke)*Quaternion(Vector3.RIGHT,-1.32),
        "Head": Quaternion(Vector3.RIGHT,.97),
        "AimPivot": Quaternion(Vector3.RIGHT,1.36)*Quaternion(Vector3.UP,.22+.09*stroke),
    }
    for side in ["L","R"]:
        var sign_x := -1. if side=="L" else 1.
        var pull := .5+.5*stroke*sign_x
        rotations["Thigh"+side] = Quaternion(Vector3.UP,sign_x*(.16+.78*pull))*Quaternion(Vector3.RIGHT,-1.29)
        rotations["Shin"+side] = Quaternion(Vector3.RIGHT,-.48)*Quaternion(Vector3.BACK,-sign_x*.68*pull)
        rotations["Foot"+side] = Quaternion(Vector3.RIGHT,.35)
    for bone in rotations:
        var index := skeleton.find_bone(bone)
        skeleton.set_bone_pose_rotation(index,skeleton.get_bone_pose_rotation(index).slerp(rotations[bone],weight))
