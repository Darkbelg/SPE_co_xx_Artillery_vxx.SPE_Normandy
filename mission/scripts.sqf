// MISSION VARAIBLES
player addRating 100000;
[player, "NoVoice"] remoteExec ["setSpeaker", -2, format["NoVoice_%1", netId player]]; // No player voice
showSubtitles false; // No radio calls
"Group" setDynamicSimulationDistance 1200;
"Vehicle" setDynamicSimulationDistance 2500;
enableEngineArtillery false; 	// Disable Artillery Computer
onMapSingleClick "_shift";	// Disable Map Clicking
//setApertureNew [1.5, 8, 14, 1]; // Less Dark Night
f_var_AuthorUID = '76561198016469048'; // Allows GUID to access Admin/Zeus features in MP.
//f_var_fogOverride = [[0,0,0],[0.1,0.005,100],[0.9,0.0155,0],[0.1,random 0.02,100]]; // Override default fog settings [[none],[Light],[heavy],[rand]].
// ====================================================================================
// F3 - Casualty Cap - Sides: west | east | resistance - Format: [SIDE,ENDING,<PERCENT>]
f_param_CasMinToStart = 1;
f_param_CasualtiesShow = true;
[nil, 2] execVM "f\casualtiesCap\f_CasualtiesCapCheck.sqf";
FAR_var_ReviveMode = 1;
f_param_groupMarkers = 0;
objectives = [];

fnc_get_random_pos_in_rect = {
    params ["_markerName"];

    private _centerPos = markerPos _markerName;
    private _markerSize = markerSize _markerName;
    private _markerDir = markerDir _markerName;

    if (markerShape _markerName != "RECTANGLE") exitWith {
        systemChat format ["Error: Marker '%1' is not a RECTANGLE.", _markerName];
        [0,0,0]
    };

    private _halfWidth = _markerSize select 0;
    private _halfHeight = _markerSize select 1;

    private _randomX_local = random(_halfWidth * 2)  -_halfWidth;
    private _randomY_local = random(_halfHeight * 2)  -_halfHeight;

    private _rotatedX_offset = _randomX_local * (cos _markerDir) - _randomY_local * (sin _markerDir);
    private _rotatedY_offset = _randomX_local * (sin _markerDir) + _randomY_local * (cos _markerDir);

    private _finalPos = [
        (_centerPos select 0) + _rotatedX_offset,
        (_centerPos select 1) + _rotatedY_offset,
        0
    ];
    
    // Snap Z to terrain height
    _finalPos set [2, getTerrainHeight _finalPos];

    _finalPos // Return the final position
};

fnc_add_projectiles_events = {
    params ["_vehicle"];
    diag_log "you called me";
    if( !isServer ) exitwith {};
    
    diag_log format ["Adding projectile events to %1", _vehicle];
    _vehicle addEventHandler ["Fired", {
	    params ["_unit", "_weapon", "_muzzle", "_mode", "_ammo", "_magazine", "_projectile", "_gunner"];
        _projectile addEventHandler ["Explode", {
            params ["_projectile", "_position", "_velocity"];
                [_position] spawn fnc_check_position;
                

        }];
    }];
};

fnc_check_position = {
    params ["_position"];
    if( !isServer ) exitwith {}; 
    diag_log format ["Checking position %1", _position];
    _closest_meters = 99999;
    _closest_marker = objNull;
    _closest_marker_points = 0;
    _closest_marker_index = -1;
    {
        _x params ["_marker_name", "_total_points"];
        _distance_between = (getMarkerPos _marker_name) distance2D _position;
        if (_distance_between < _closest_meters && _total_points < 100) then {
            _closest_meters = _distance_between;
            _closest_marker = _marker_name;
            _closest_marker_points = _total_points;
            _closest_marker_index = _forEachIndex;
        };
    } forEach objectives;

    if (_closest_marker isEqualTo objNull) exitWith {};

    _position_marker_name = format ["%1_%2",_closest_marker, hashValue (toString _position)];
    _objectiveMarker = createMarker [_position_marker_name, _position];
    _objectiveMarker setMarkerType "hd_dot";

    diag_log format ["Closest marker: %1, Distance: %2", _closest_marker, _closest_meters];
    diag_log format ["Position marker: %1", _position_marker_name];

    if (_closest_meters <= 150) then {
        [west, [_position_marker_name, _closest_marker], ["Objective hit!", format ["Projectile hit near %1", (toUpper _closest_marker) regexReplace ["_", " "]], ""], objNull, "SUCCEEDED", -1, false] call BIS_fnc_taskCreate;
        objectives set [_closest_marker_index, [_closest_marker,((100 - (_closest_meters - 50)) + objectives#_closest_marker_index#1)]];
        if(objectives#_closest_marker_index#1 >= 100) then {
            [_closest_marker, "SUCCEEDED", true] call BIS_fnc_taskSetState;
            [] spawn fnc_create_counter_attack;
        };

    } else {
        if(_closest_meters <= 500) then {
            [west, [_position_marker_name, _closest_marker], ["Objective mis!", format ["Projectile hit near %1",  (toUpper _closest_marker) regexReplace ["_", " "]], ""], objNull, "FAILED", -1, false] call BIS_fnc_taskCreate;
        };
    };
};

fnc_create_counter_attack = {
    _qrf_force = floor (random 5);

    if(time > 1800) then {
        _qrf_force = floor (random 6);
    };
    diag_log format ["Counter attack force: %1", _qrf_force];
    sleep (60 + random 30);
    switch (_qrf_force) do {
        case 1: {
            diag_log "fnc_counter_attack_gi";
            [] spawn fnc_counter_attack_gi;
        };
        case 2: {
            diag_log "fnc_counter_attack_bombing_run";
            [] spawn fnc_counter_attack_bombing_run;
        };
        case 3: {
            diag_log "fnc_counter_attack_rockets";
            [] spawn fnc_counter_attack_rockets;
        };
        case 4: {
            diag_log "fnc_counter_attack_artillery";
            [] spawn fnc_counter_attack_artillery;
        };
        case 5: {
            diag_log "fnc_counter_attack_tank";
            [] spawn fnc_counter_attack_tank;
        };
        default {
            diag_log "No Counter attack";
         };
    };
};

fnc_counter_attack_gi = {
    _target_arr = selectRandom ((playableUnits + switchableUnits) select {alive _x && isTouchingGround _x});
    _target_arr_position = getPos _target_arr;

    _gi_spawn_position = [_target_arr_position, 500, 1000,5] call BIS_fnc_findSafePos;
    _grp = [_gi_spawn_position, independent, configFile >> "CfgGroups" >> "Indep" >> "SPE_US_ARMY" >> "Infantry_101st_AB" >> "SPE_US_101AB_Rifle_Team"] call BIS_fnc_spawnGroup;
    sleep 1;
    {
        _x params ["_unit"];
        _unit enableStamina false;     
        _unit allowFleeing 0;   
    } forEach units _grp;
    [_grp,group _target_arr] spawn BIS_fnc_stalk;
};
fnc_counter_attack_bombing_run = {
    params [["_victim",objNull]];

    _target_arr = _victim;
    // Get our victim
    if (_target_arr isEqualTo objNull) then {
        _target_arr = selectRandom ((playableUnits + switchableUnits) select {alive _x && isTouchingGround _x});
    };
    
    _target_arr_position = getPos _target_arr;
    diag_log format ["Target array: %1", _target_arr];

    _plane_spawn_position = [_target_arr_position, 1500, 2000, 0, 1] call BIS_fnc_findSafePos;
    // spawn scout plane one
    _plane = [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100]] call fnc_counter_attack_scout_plane;
    // spawn scout plane two
    sleep 2;
    [_target_arr_position, _plane_spawn_position  vectorAdd [100,100,100], "return"] call fnc_counter_attack_scout_plane;
    // Wait one minute
    sleep (60 + random 30);
    // Do bombing run
    _initArguments = format ["
    this setVariable ['BIS_fnc_initModules_disableAutoActivation', false, true];
    this setVariable ['vehicle','SPE_P47'];
    this setVariable ['type',%1];
    this setDir %2;
        ",3, (_plane getDir (_target_arr_position))];
        private _moduleGroup = createGroup sideLogic; 
        "ModuleCAS_F" createUnit [ 
        _target_arr_position, 
        _moduleGroup, 
        _initArguments
        ];
    // Wait one minute
    sleep (60 + random 30);
    // Spawn one scout plane
    [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100], "reverse"] call fnc_counter_attack_scout_plane;
    // Check if the targeted person has moved beyond
    if(_target_arr_position distance2D (getPos _target_arr) <= 300 && alive _target_arr) then {
        sleep (60 + random 30);
        [_target_arr] spawn fnc_counter_attack_bombing_run;
    }
};
fnc_counter_attack_rockets = {
        params [["_victim",objNull]];

    _target_arr = _victim;
    // Get our victim
    if (_target_arr isEqualTo objNull) then {
        _target_arr = selectRandom ((playableUnits + switchableUnits) select {alive _x && isTouchingGround _x});
    };
    
    _target_arr_position = getPos _target_arr;
    diag_log format ["Target array: %1", _target_arr];

    _plane_spawn_position = [_target_arr_position, 1500, 2000, 0, 1] call BIS_fnc_findSafePos;
    // spawn scout plane one
    _plane = [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100]] call fnc_counter_attack_scout_plane;
    // Wait one minute
    sleep (60 + random 30);
    [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100], "reverse"] call fnc_counter_attack_scout_plane;
    sleep 10;
    _artillery_ranging_spawn_position = [_target_arr_position, 150, 300, 0, 1] call BIS_fnc_findSafePos;
    // Do bombing run
	_initArguments = format ["
	this setVariable ['BIS_fnc_initModules_disableAutoActivation', false, true];
	this setVariable ['type','SPE_R_M8_A3_Module'];
	this setVariable ['count',1];
	this setVariable ['firingData',['rocket',1,1,1]];
		","SPE_R_M8_A3_Module"];
		private _moduleGroup = createGroup sideLogic; 
		"SPE_ModuleBarrage_F" createUnit [ 
		_artillery_ranging_spawn_position, 
		_moduleGroup, 
		_initArguments
		];
    // Wait one minute
    sleep (60 + random 30);
    _plane = [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100]] call fnc_counter_attack_scout_plane;
    sleep 10;
    _initArguments = format ["
	this setVariable ['BIS_fnc_initModules_disableAutoActivation', false, true];
	this setVariable ['type','SPE_R_M8_A3_Module'];
	this setVariable ['count',20];
	this setVariable ['firingData',['rocket',1,1,1]];
		","SPE_R_M8_A3_Module"];
		private _moduleGroup = createGroup sideLogic; 
		"SPE_ModuleBarrage_F" createUnit [ 
		_target_arr_position, 
		_moduleGroup, 
		_initArguments
		];
    sleep (60 + random 30);
    // Spawn one scout plane
    [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100], "reverse"] call fnc_counter_attack_scout_plane;
    // Check if the targeted person has moved beyond
    if(_target_arr_position distance2D (getPos _target_arr) <= 300 && alive _target_arr) then {
        sleep (60 + random 30);
        [_target_arr] spawn fnc_counter_attack_rockets;
    }
};
fnc_counter_attack_artillery = {
    params [["_victim",objNull]];

    _target_arr = _victim;
    // Get our victim
    if (_target_arr isEqualTo objNull) then {
        _target_arr = selectRandom ((playableUnits + switchableUnits) select {alive _x && isTouchingGround _x});
    };
    
    _target_arr_position = getPos _target_arr;
    diag_log format ["Target array: %1", _target_arr];

    _plane_spawn_position = [_target_arr_position, 1500, 2000, 0, 1] call BIS_fnc_findSafePos;
    // spawn scout plane one
    _plane = [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100]] call fnc_counter_attack_scout_plane;
    // Wait one minute
    sleep (60 + random 30);
    [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100], "reverse"] call fnc_counter_attack_scout_plane;
    sleep 10;
    _artillery_ranging_spawn_position = [_target_arr_position, 150, 300, 0, 1] call BIS_fnc_findSafePos;
    // Do bombing run
	_initArguments = format ["
	this setVariable ['BIS_fnc_initModules_disableAutoActivation', false, true];
	this setVariable ['type','SPE_M101_M1_HE_Arty'];
	this setVariable ['count',1];
	this setVariable ['firingData',['howitzer',5,10,5]]"];
		private _moduleGroup = createGroup sideLogic; 
		"SPE_ModuleBarrage_F" createUnit [ 
		_artillery_ranging_spawn_position, 
		_moduleGroup, 
		_initArguments
		];
    // Wait one minute
    sleep (60 + random 30);
    _plane = [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100]] call fnc_counter_attack_scout_plane;
    sleep 10;
    _initArguments = format ["
	this setVariable ['BIS_fnc_initModules_disableAutoActivation', false, true];
	this setVariable ['type','SPE_M101_M1_HE_Arty'];
	this setVariable ['count',20];
	this setVariable ['firingData',['howitzer',5,10,5]];"];
		private _moduleGroup = createGroup sideLogic; 
		"SPE_ModuleBarrage_F" createUnit [ 
		_target_arr_position, 
		_moduleGroup, 
		_initArguments
		];
    sleep (60 + random 30);
    // Spawn one scout plane
    [_target_arr_position, _plane_spawn_position  vectorAdd [0,0,100], "reverse"] call fnc_counter_attack_scout_plane;
    sleep 10;
    // Check if the targeted person has moved beyond
    if(_target_arr_position distance2D (getPos _target_arr) <= 300 && alive _target_arr) then {
        sleep (60 + random 30);
        [_target_arr] spawn fnc_counter_attack_artillery;
    }
};
fnc_counter_attack_tank = {
    _target_arr = selectRandom ((playableUnits + switchableUnits) select {alive _x && isTouchingGround _x});
    _target_arr_position = getPos _target_arr;

    _gi_spawn_position = [_target_arr_position, 500, 1000] call BIS_fnc_findSafePos;

    [_gi_spawn_position, _target_arr_position getDir _gi_spawn_position, "SPE_M4A0_75_Early", independent] call BIS_fnc_spawnVehicle params ["_vehicle", "_crew", "_grp"];
    sleep 1;
    [_grp,group _target_arr] spawn BIS_fnc_stalk;
};
fnc_counter_attack_scout_plane = {
    params ["_target_arrtillery_pos","_plane_spawn_position",["_second_waypoint", ""]];
    _otherSidePosition = _target_arrtillery_pos vectorAdd (_target_arrtillery_pos vectorDiff _plane_spawn_position);
    
    _plane = objNull;

    if (_second_waypoint == "reverse") then {
        _plane = createVehicle ["SPE_P47", _otherSidePosition, [], 0, "FLY"];

    } else {
        _plane = createVehicle ["SPE_P47", _plane_spawn_position, [], 0, "FLY"];
    };
    _grp = createVehicleCrew _plane;
    _plane setDir (_plane getDir _target_arrtillery_pos);    
    _plane setVelocityModelSpace[0,100,0];
    (driver _plane) lookAt _target_arrtillery_pos;

    _plane flyInHeight 100;
    _plane setSpeedMode "LIMITED";
    _plane setBehaviour "CARELESS";

    _wp = _grp addWaypoint [_target_arrtillery_pos, 0];
    
    _wp2 = objNull;
    if(_second_waypoint == "return") then {
        _wp2 = _grp addWaypoint [_plane_spawn_position, 1]; 
        _wp2 setWaypointSpeed "FULL";
    } else {
        if(_second_waypoint == "reverse") then {
            _wp2 = _grp addWaypoint [_plane_spawn_position, 1];
        } else {
            _wp2 = _grp addWaypoint [_otherSidePosition, 1];
        };
    };
    _wp2 setWaypointStatements['true', "(vehicle this) call fnc_clean_plane"];

    _plane;
};

fnc_clean_plane = {
    params ["_plane"];

    if (alive _plane) then {
		_group = group _plane;
		_crew = crew _plane;
		deletevehicle _plane;
		{deletevehicle _x} foreach _crew;
		deletegroup _group;
	};
};

fnc_create_objective = {
    _number = count objectives;
    _objective_name = format ["trp_%1", _number];
    _objective = "objective_area" call fnc_get_random_pos_in_rect;
    _objectiveMarker = createMarker [_objective_name, _objective];
    _objectiveMarker setMarkerType "hd_destroy";
    _objectiveMarker setMarkerText format ["TRP %1",_number];

    [west, _objective_name, [format ["Provide fire support for TRP %1",_number], format ["Fire mission TRP %1", _number],""], objNull, "CREATED", -1, false] call BIS_fnc_taskCreate;

    objectives pushBack [_objective_name, 0];
};

fnc_complete_all_objectives = {
    {
        _x params ["_marker_name", "_total_points"];
        objectives set [_forEachIndex, [_marker_name, 100]];
    } forEach objectives;
};

if( isServer ) then {
    [] spawn {
        sleep 300; // 5 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 600;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 15 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 300;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 20 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 300;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 25 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 600;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 35 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 300;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 40 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 300;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 45 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 60;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 46 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 60;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 47 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 60;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 48 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 60;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 49 minutes
        [] spawn fnc_create_objective;
        _waitTime = time + 60;
        waitUntil { sleep 1; if(objectives#((count objectives)-1)#1 >= 100 || time >= _waitTime) exitwith {true};false};
        // 50 minutes
        [] spawn fnc_create_objective;
        while {true} do {
            _sum_total_points = 0;
            {
                _x params ["_marker_name", "_total_points"];
                _sum_total_points = _sum_total_points + _total_points;
            } forEach objectives;
            if( _sum_total_points >= (100*count (objectives))) then {
                break;
            };
            sleep 5;
        };
        ["End1"] call BIS_fnc_endMissionServer; 
    };

    addMissionEventHandler ["EntityKilled", {
		params ["_killed", "_killer", "_instigator"];
		// diag_log text format ["Killed: %1, Killer: %2, Instigator: %3", _killed, _killer, _instigator];
		if(typeOf _killed == "SPEX_GER_Bedford_MWD") then {
			[west,1] remoteExecCall ["f_fnc_updateCas", 2];
		};
		if(typeOf _killed == "SPE_leFH18") then {
			[west,5] remoteExecCall ["f_fnc_updateCas", 2];
		};
		if(typeOf _killed == "SPEX_GER_Bedford_MWD_Fuel" || typeOf _killed == "SPEX_GER_Bedford_MWD_Repair" || typeOf _killed == "SPEX_GER_Bedford_MWD_Ammo") then {
			[west,10] remoteExecCall ["f_fnc_updateCas", 2];
		};
	}];
};
