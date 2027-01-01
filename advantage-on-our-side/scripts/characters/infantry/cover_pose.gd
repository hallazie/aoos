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
