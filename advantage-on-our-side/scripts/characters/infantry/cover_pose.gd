extends RefCounted
## 根据掩体姿态修正人形骨骼的移动动画，使步兵能够隐蔽和探身射击。

static func apply(skeleton: Skeleton3D, crouch: float, lean: float, pitch: float):
    var hips := skeleton.find_bone("Hips")
    var head := skeleton.find_bone("Head")
    var pivot := skeleton.find_bone("AimPivot")
    var spine := skeleton.find_bone("Spine")
    var tilt := Quaternion(Vector3.BACK,lean*.30)
    if crouch > 0.:
        var hip := skeleton.get_bone_pose_position(hips)
        var t := smoothstep(0.,1.,crouch)
        hip.y = lerpf(hip.y,.383,t)
        skeleton.set_bone_pose_position(hips,hip)
        # Keep both boots grounded while shifting the left foot forward
        # and lowering the right knee to the floor. The spine stays upright.
        for side in ["L","R"]:
            var thigh := skeleton.find_bone("Thigh"+side)
            var shin := skeleton.find_bone("Shin"+side)
            var foot := skeleton.find_bone("Foot"+side)
            var forward := -.275 if side=="L" else .274
            var ankle := lerpf(.079 if side=="R" else -.079,forward,t)
            var length_y := -skeleton.get_bone_rest(shin).origin.y - skeleton.get_bone_rest(foot).origin.y
            var drop := hip.y - (skeleton.get_bone_global_rest(hips).origin.y - length_y)
            var bend := acos(clampf(Vector2(drop,ankle).length()/length_y,0.,1.))
            var angle := atan2(-ankle,drop)
            skeleton.set_bone_pose_rotation(thigh,Quaternion(Vector3.RIGHT,angle+bend))
            skeleton.set_bone_pose_rotation(shin,Quaternion(Vector3.RIGHT,-2.*bend))
            skeleton.set_bone_pose_rotation(foot,Quaternion(Vector3.RIGHT,bend-angle))
        skeleton.set_bone_pose_rotation(head,skeleton.get_bone_pose_rotation(head).slerp(Quaternion.IDENTITY,t))
        skeleton.set_bone_pose_rotation(pivot,Quaternion(Vector3.UP,.46*t)*Quaternion(Vector3.RIGHT,lerpf(pitch,.21,t)))
    skeleton.set_bone_pose_rotation(spine,skeleton.get_bone_pose_rotation(spine)*tilt)
