class_name WalkMesh
extends RefCounted
## ناس بيمشوا: أشكال من بلندر (assets/people/walk_*.res، بتتعمل في gen_people_tool.gd)، ورجلينهم ويدينهم بتتحرك في walkers.gdshader (من غير عضام).
## UV2.x = الحتة البتتحرك + وزنها، UV2.y = ارتفاع المفصل. +x شمالو، والوش +z.

enum {BODY, LEG_L, LEG_R, ARM_L, ARM_R, HAND_BAG, HEAD_LOAD, SKIRT, BACK_BAG, HEAD}
const KEYS := ["man", "woman", "youth", "girl"]

static func mesh(key: String) -> ArrayMesh: return load(People.DIR + "walk_" + key + ".res")
