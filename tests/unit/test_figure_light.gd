extends GutTest
## The soft edge light over every figure (scenes/battle/rim.gdshader), which lifts it off the floor.


func test_every_part_gets_the_edge_light_and_it_fades_with_the_figure() -> void:
	var figure: Figure = autofree(Figure.build(&"knight", Color.BLUE))
	var rim: ShaderMaterial = figure.materials()[0].next_pass as ShaderMaterial
	assert_not_null(rim, "an edge-light pass after the figure's own material")
	for material: StandardMaterial3D in figure.materials():
		assert_eq(material.next_pass, rim, "one pass shared by all of this figure's parts")
	figure.paint(Color.WHITE, 0.0, 0.0, 0.4)
	assert_almost_eq(float(rim.get_shader_parameter(&"alpha")), 0.4, 0.001, "a fading figure's edge fades too")
	var other: Figure = autofree(Figure.build(&"knight", Color.BLUE))
	assert_ne(other.materials()[0].next_pass, rim, "each figure fades on its own")
