extends SceneTree

func _initialize():
    run.call_deferred()

func run():
    var existing = Node.get_orphan_node_ids()
    var story = root.get_node("StorySession")
    story.offline_size = 6
    story.offline_away_size = 6
    story.offline_controller = 0
    change_scene_to_file("res://scenes/offline_match.tscn")
    await scene_changed
    var page = current_scene
    page.set_process(false)
    var g = page.game
    var bad = 0
    var accuracy = load("res://scripts/reception_accuracy.gd")
    if accuracy.dig_spread(5.,65.).x >= accuracy.dig_spread(30.,65.).x: bad += 1
    if accuracy.dig_spread(5.,90.).x >= accuracy.dig_spread(5.,50.).x: bad += 1
    for side in 2:
        var secondary = -1
        var primary = -1
        var left = -1
        var right = -1
        var middle = -1
        for i in g.slots_for(side):
            var route = g.attack_route_for(i)
            if g.lineup_role(i) == 0: primary = i
            elif g.lineup_role(i) == 1: secondary = i
            if route == "left": left = i
            if route == "right": right = i
            if route == "middle": middle = i
        if mini(mini(primary,secondary),mini(mini(left,right),middle)) < 0:
            bad += 1
            continue
        g.players[secondary].position = Vector3(0,.04,2)
        if not g.secondary_set_route_allowed(secondary,left): bad += 1
        if g.secondary_set_route_allowed(secondary,right): bad += 1
        if g.secondary_set_route_allowed(secondary,middle): bad += 1
        if not g.secondary_set_route_allowed(primary,middle): bad += 1
        var old = g.active_identities.get(secondary,-1)
        g.active_identities[secondary] = 6
        if not g.secondary_set_route_allowed(secondary,left): bad += 1
        if not g.secondary_set_route_allowed(secondary,right): bad += 1
        g.active_identities[secondary] = old
        for i in g.slots_for(side):
            var target: Vector3 = g.dig_target(i)
            var depth: float = g.Net.NET_Z - target.z
            if depth < 2.5 or depth > 3. or not target.is_equal_approx(g.DIG_TARGET): bad += 1
    print("Dig and set outlet failures ",bad)
    unload_current_scene()
    await process_frame
    await process_frame
    for id in Node.get_orphan_node_ids():
        if id in existing: continue
        var orphan = instance_from_id(id)
        if is_instance_valid(orphan) and orphan.get_parent() == null: orphan.free()
    quit(int(bad > 0))
