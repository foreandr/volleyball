shader_type spatial;
	uniform bool gray; uniform float shout; uniform int beard_style; uniform int stache=-1; uniform vec4 beard_tone:source_color; uniform float temple_recess;
	uniform vec4 tone:source_color;
	varying vec3 p;
	void vertex(){p=vec3(UV2,COLOR.r*.6-.3);VERTEX+=NORMAL*.002;}
	void fragment(){
		float grain=fract(sin(dot(floor(p.xy*2100.)+floor(p.z*1900.),vec2(12.9898,78.233)))*43758.54);
		float line=1.685+.065*smoothstep(-.055,.075,p.z)+.01*abs(sin(p.x*32.));
		float temple=smoothstep(.035,.077,abs(p.x))*smoothstep(-.008,.058,p.z);
		line+=temple*temple_recess;
		// Crop above the ear and leave a narrow tapered sideburn in front of it.
		float side=smoothstep(.055,.077,abs(p.x));
		float ear_arch=exp(-pow(abs(p.z+.017)/.028,2.));
		float sideburn=exp(-pow(abs(p.z-.025)/.012,2.));
		line+=side*(.017*ear_arch-(.027+.38*temple_recess)*sideburn);
		// Short growth blends the hairline into the longer moving locks.
		float comb=p.x*2100.+p.z*540.+sin(p.y*55.+p.x*33.)*4.;
		float fibers=cos(comb)*(1.-smoothstep(.9,3.,fwidth(comb)));
		float edge_height=p.y-line+.0028*fibers;
		float growth=smoothstep(-.006,.020,edge_height);
		bool scalp=gray && growth>grain;
		float edge=1.632+.020*smoothstep(.04,.078,abs(p.x));
		float cheek=smoothstep(-.005,.009,edge-p.y);
		float taper=smoothstep(1.551,1.566,p.y)*smoothstep(.005,.018,p.z);
		float lip=exp(-dot(vec2(p.x/.031,(p.y-1.624)/.009),vec2(p.x/.031,(p.y-1.624)/.009)));
		float density=cheek*taper*(1.-lip)*(.78+.18*(1.-smoothstep(1.58,1.62,p.y)));
		// Sweep the moustache down toward the corners, leaving the lip and philtrum visible.
		float wing=abs(p.x)/.033;
		float lip_line=1.637-.009*wing*wing;
		float moustache=(1.-smoothstep(.78,1.,wing))*(1.-smoothstep(.002,.006,abs(p.y-lip_line)))
			*smoothstep(.045,.068,p.z)*(.62+.38*smoothstep(.001,.007,abs(p.x)));
		density=max(density,.91*moustache);
		if(!gray){
			if(beard_style==1) density*=.43;
			if(beard_style==2) density=moustache;
			if(beard_style==3) density=max(moustache,density*(1.-smoothstep(.024,.039,abs(p.x))));
		}
		if(stache>=0 && !gray){density=beard_style==0 ? 0. : density*(1.-smoothstep(1.628,1.635,p.y)); density=max(density,moustache*float(stache)*.5);}
		bool jaw=(gray || beard_style>0 || stache>0) && abs(p.x)<.092 && density>grain;
		vec2 mouth=vec2(p.x/.028,(p.y-1.625+.010*shout)/(.002+.014*shout));
		bool open_mouth=gray && shout>.035 && p.z>.04 && dot(mouth,mouth)<1.;
		if(!scalp && !jaw && !open_mouth) discard;
		float strand=.5+.5*cos(p.y*620.+abs(p.x)*390.+p.z*160.);
		float silver=gray ? smoothstep(.37,.88,grain)*(.26+.32*strand) : 0.;
		ALBEDO=mix(tone.rgb,tone.rgb*1.65,silver)*(.72+.47*grain);
		if(scalp){
			float root_light=1.-smoothstep(.018,.055,edge_height);
			ALBEDO*=(1.+.34*fibers)*(1.+.36*root_light);
			// Group short silver fibers into locks combed toward the nape.
			float flow=p.x*810.+3.2*sin(p.y*48.+p.z*18.)+.7*sin(p.x*135.);
			float lock=.5+.5*cos(flow)*(1.-smoothstep(.85,3.,fwidth(flow)));
			float salt=smoothstep(.35,.76,.58*lock+.42*grain);
			ALBEDO=tone.rgb*mix(.36,1.20,salt)*(.88+.18*fibers);
		}
		if(jaw){
			if(stache>=0 && !gray) ALBEDO=beard_tone.rgb*(.72+.47*grain);
			float whisker=p.y*1850.+abs(p.x)*mix(820.,350.,moustache)+p.z*460.;
			float fiber=cos(whisker)*(1.-smoothstep(.7,2.8,fwidth(whisker)));
			ALBEDO*= (.70+.30*strand)*(.92+.20*fiber-.19*moustache);
		}
		if(open_mouth){
			float teeth=smoothstep(.40,.62,mouth.y)*(1.-smoothstep(.78,.98,abs(mouth.x)));
			float tongue=(1.-smoothstep(-.72,-.32,mouth.y))*(1.-smoothstep(.32,.92,abs(mouth.x)));
			ALBEDO=mix(vec3(.039,.008,.012),vec3(.28,.056,.068),tongue);
			ALBEDO=mix(ALBEDO,vec3(.71,.66,.55),teeth);
		}
		ROUGHNESS=.94;
	}
