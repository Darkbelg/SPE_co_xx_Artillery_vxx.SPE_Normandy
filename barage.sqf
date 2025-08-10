params ["_logic", "_units", "_activated"];
if (_logic call BIS_fnc_isCuratorEditable) then {
	waitUntil {
		!isNil {
			_logic getVariable "type"
		} || isNull _logic
	};
};
if (isNull _logic) exitWith {};
if !(isDedicated) then
{
	if ({
		local _x
	} count (objectCurators _logic) > 0) then {
		private _firingData =	_logic getVariable "firingData";
		private _ammo = _logic getVariable ["type", ""];
		private _rounds = _logic getVariable ["count", 0];
		if (isNil "_firingData") then {
			{
				private _type = gettext (_x >> "value");
				if (_type isEqualTo _ammo) exitWith {
					_rounds = (getNumber (_x >> "count"));
					_logic setVariable ["count", _rounds];
					_firingData = getArray (_x >> "firingData");
					_logic setVariable ["firingData", _firingData];
				};
			} forEach ((configFile >> "cfgvehicles" >> typeof _logic >> "arguments" >> "type" >> "values") call BIS_fnc_returnChildren);
		};
		_firingData params ["_gunType"];
		private _radius = switch (_gunType) do {
			case "mortar": {
				50;
			};
			case "howitzer": {
				100;
			};
			case "rocket": {
				150;
			};
			default {
				150
			};
		};
		private _scale = linearConversion [0, 125, (_radius+10), 0, 1, false];
		private _targetArea = createSimpleObject ["a3\Modules_F_Curator\Ordnance\surfaceRocket.p3d", (getPosWorld _logic), true];
		_targetArea attachTo [_logic, [0, 0, 0]];
		_targetArea setDir ((direction _logic) - 180);
		_targetArea setObjectScale _scale;
		_targetArea hideObject true;

		[_logic, _targetArea] spawn
		{
			waitUntil {
				sleep 0.1;
				!isNull (getAssignedCuratorLogic player)
			};
			params ["_logic", "_targetArea"];
			private _Curator = getAssignedCuratorLogic player;
			private _hideObjects = (_Curator getvariable ["spe_hideObjects", []]);

			_hideObjects = _hideObjects + [_targetArea];
			_Curator setVariable ["spe_hideObjects", _hideObjects];

			if !(isNil {
				uiNameSpace getVariable "SPE_Display_RscDisplayCurator"
			}) then
			{
				_targetArea hideObject false;
			};
		};

		[_logic, _targetArea] spawn
		{
			waitUntil {
				sleep 1;
				isNull (_this#0)
			};
			deleteVehicle (_this#1);
		};
	};
};

if !(isServer) exitWith {};
if (_activated) then {
	private _ammo = _logic getVariable ["type", ""];
	private _rounds = _logic getVariable ["count", 0];
	private _firingData =	_logic getVariable ["firingData", nil];
	if (isNil "_firingData") then {
		{
			private _type = gettext (_x >> "value");
			if (_type isEqualTo _ammo) exitWith {
				_rounds = (getNumber (_x >> "count"));
				_logic setVariable ["count", _rounds];
				_firingData = getArray (_x >> "firingData");
				_logic setVariable ["firingData", _firingData];
			};
		} forEach ((configFile >> "cfgvehicles" >> typeof _logic >> "arguments" >> "type" >> "values") call BIS_fnc_returnChildren);
	};
	if (_ammo != "") then {
		private _dirVar = _fnc_scriptname + typeOf _logic;
		_logic setDir (missionNamespace getVariable [_dirVar, direction _logic]);
		private _pos = getPosATL _logic;
		private _posAmmo = +_pos;
		_posAmmo set [2, 0];
		private _dir = direction _logic;
		private _altitude = 0;
		private _velocity = [];
		private _attach = false;
		private _radio = "SentGenIncoming";
		private _delay = 60;
		private _hint = ["Curator", "PlaceOrdnance"];
		private _radius = 125;
		private _rocket = false;
		private _projectiles = [];

		private _fnc_playRadio = {
			if (_radio != "") then {
				{
					if (_x distance2D _logic < 100) then {
						private _side = side group _x;
						if (_side in [east, west, resistance, civilian]) then {
							if (time > _x getVariable ["BIS_fnc_moduleProjectile_radio", -_delay]) then {
								if (missionNamespace getVariable ["SPE_ModuleBarrage_showRadioChatMessage", false]) then {
									[[_side, _radio, "side"], "bis_fnc_sayMessage", _x] call BIS_fnc_MP;
								};
								_x setVariable ["BIS_fnc_moduleProjectile_radio", time + _delay];
							};
						};
					};
				} forEach allPlayers;
			};
		};
		if (count _hint > 0 && {
			count objectCurators _logic > 0
		}) then {
			[[_hint, nil, nil, nil, nil, nil, nil, true], "bis_fnc_advHint", objectCurators _logic] call BIS_fnc_MP;
		};
		if (count _firingData == 4) then {
			_firingData params ["_gunType", "_numberofGuns", "_reloadDelay", "_barrageDelay"];
			_altitude = (_logic getVariable ["altitude", _altitude]) call BIS_fnc_parseNumberSafe;
			_radio = _logic getVariable ["radio", _radio];
			private _currentGun = 1;

			[] call _fnc_playRadio;

			for "_i" from 1 to _rounds do {
				if (isNull _logic) exitWith {
					{
						deleteVehicle _x
					} forEach _projectiles;
				};
				if (getPosATL _logic distance _pos > 0 || direction _logic != _dir) then {
					_pos = getPosATL _logic;
					_posAmmo = +_pos;
					_posAmmo set [2, 0];
					_dir = direction _logic;
					missionNamespace setVariable [_dirVar, _dir];
				};
				private _posAmmo = [_posAmmo, _radius] call BIS_fnc_randomPosTrigger;
				switch (_gunType) do {
					case "mortar": {
						_altitude = 1000;
						_velocity = [0, 0, -100];
						_radius = 50;
					};
					case "howitzer": {
						_posAmmo = [_posAmmo, 500, _dir + 180] call BIS_fnc_relPos;
						_altitude = 1000 - ((getTerrainHeightASL _posAmmo) - (getTerrainHeightASL _pos));
						_posAmmo set [2, _altitude];
						_velocity = [sin _dir * 68, cos _dir * 68, -100];
						_radius = 100;
					};
					case "rocket": {
						_posAmmo = [_posAmmo, 500, _dir + 180] call BIS_fnc_relPos;
						_altitude = 1000 - ((getTerrainHeightASL _posAmmo) - (getTerrainHeightASL _pos));
						_posAmmo set [2, _altitude];
						_velocity = [sin _dir * 68, cos _dir * 68, -100];
						_radius = 150;
						_rocket = true;
					};
					default {
						["Ammo simulation '%1' is not supported", _gunType] call BIS_fnc_error;
					};
				};
				_posAmmo set [2, _altitude];
				private _projectile = createVehicle [_ammo, _posAmmo, [], 0, "none"];
				_projectile setPos _posAmmo;
				_projectile setVelocity _velocity;
				_projectiles pushBack _projectile;

				if (_numberofGuns > 1 && _currentGun != _numberofGuns) then {
					sleep (0.3 + random 0.5);
					_currentgun = _currentgun+1;
				} else {
					_currentGun = 1;
					sleep _reloadDelay;
				};
			};
			waitUntil {
				sleep 1;
				{
					alive _x
				} count _projectiles == 0
			};
			if (count objectCurators _logic > 0) then {
				sleep 1;

				deleteVehicle _logic;
			} else {
				private _repeat = _logic getVariable ["repeat", 0] > 0;
				if (_repeat) then {
					sleep _barrageDelay;
					[_logic, _units, _activated] call SPE_fnc_moduleBarrage;
				} else {
					deleteVehicle _logic;
				};
			};
		} else {
			deleteVehicle _logic;
		};
	} else {
		["Cannot create projectile, 'ammo' config attribute is missing in %1", typeOf _logic] call BIS_fnc_error;
	};
};