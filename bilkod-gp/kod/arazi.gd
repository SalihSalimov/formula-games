class_name Arazi
extends Resource
## Önceden hesaplanmış arazi örgüsü ve ağaç yerleri (araclar/arazi_pisir.gd üretir).
@export var mesh: ArrayMesh
@export var agac_yer := PackedVector3Array()
@export var agac_tur := PackedInt32Array()
@export var agac_boy := PackedFloat32Array()
@export var agac_yon := PackedFloat32Array()
