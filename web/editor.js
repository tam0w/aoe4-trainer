
// The editor owns a working copy only. Godot validates all drafts, imports and
// shared URLs before they can run or replace a saved scenario.
(() => {
    'use strict';
    let root, finish, config, data, selected, mode, change, drag, observer;
    let center, scale, handles, undo, redo, lastSaved;
    const game = document.getElementById('canvas');
    const node = (tag, parent, text, cls) => {
        const item = document.createElement(tag);
        if (cls) item.className = cls;
        if (text != null) item.textContent = text;
        parent.append(item);
        return item;
    };
    const button = (parent, text, fn, cls) => {
        const b = node('button', parent, text, cls);
        b.onclick = fn;
        return b;
    };
    const names = v => ({manatarms:'Man-at-arms',siege:'Trebuchet',ram:'Battering ram',produce_ram:'Battering ram'})[v] || v.replace(/^(tech_upgrade_|produce_|train_)/,'').replaceAll('_',' ').replace(/^./, c=>c.toUpperCase());
    const label = (u,i) => (i+1)+'. '+(u.enemy?'Enemy ':'')+(u.count>1?u.count+' × ':'')+names(u.kind)+(u.at?' · '+u.at+'s':'');
    const state = () => JSON.stringify(data);
    const el = key => root.querySelector(key);
    const say = text => { if (root) el('[role=alert]').textContent=text; };
    const snapshot = () => ({json:state(), selected});
    function record(before=snapshot()) {
        if (undo.at(-1)?.json!==before.json) undo.push(before);
        if (undo.length>80) undo.shift();
        redo.length=0;
        say('');
    }
    function restore(stack, other) {
        if (drag || !stack.length) return;
        other.push(snapshot());
        const prior = stack.pop();
        data=JSON.parse(prior.json);
        change=null;
        say('');
        select(prior.selected.section,prior.selected.i);
    }
    // One history entry per continuous edit. Store the old value on the
    // first keystroke so Undo works even before the input loses focus.
    function edit(input, apply) {
        const prior=snapshot();
        apply();
        if(prior.json===state())return;
        if(change!==input) record(prior);
        change=input;
        say('');
        draw();
    }
    function select(section, i) {
        selected={section,i};
        change=null;
        mode='';
        el('.inspect').scrollTop=0;
        render();
    }
    const views=()=>data.bookmarks||[];
    const slots=()=>Array.from({length:8},(_,i)=>i+1);
    const cameraGoal=slot=>data.goals.find(g=>g.rule==='camera' && g.slot===slot);
    const bookmark=slot=>views().find(b=>b.slot===slot);
    const usesSites=()=>data.mix==='views'&&data.goals.some(g=>g.rule==='camera'&&g.precise);
    const siteViews=()=>{
        if(!usesSites())return [];
        return [{slot:1,x:2350,y:850},{slot:2,x:3300,y:2750}].filter(b=>!bookmark(b.slot)).map(b=>{
            const linked=cameraGoal(b.slot);
            return linked?{slot:b.slot,x:linked.x,y:linked.y}:b;
        });
    };
    const freeCameraSlot=except=>slots().find(slot=>!data.goals.some(g=>g!==except&&g.rule==='camera'&&g.slot===slot));
    function syncView(item) {
        const linked=item.rule==='camera'?bookmark(item.slot):views().includes(item)?cameraGoal(item.slot):null;
        if(linked){linked.x=item.x;linked.y=item.y}
    }
    function setCameraSlot(goal,slot,old=goal.slot) {
        const view=bookmark(slot);
        goal.slot=slot;
        if(view){goal.x=view.x;goal.y=view.y}
        const before='apply_camera_location_'+old,after='apply_camera_location_'+slot;
        const update=text=>text.replaceAll('['+before+']','['+after+']');
        goal.hint=update(goal.hint);
        for(const step of goal.guide||[]){
            if(step.command===before)step.command=after;
            step.text=update(step.text);
        }
    }
    const idleQueue=g=>g.rule==='queue' && g.precise && g.key==='train_villager';
    const guideTargets=g=>(g.guide||[]).filter(step=>['select','order'].includes(step.until));
    function remap(section, index) {
        for(const g of data.goals){
            if(section==='goals' && g.after>=0) g.after=index(g.after);
            if(section==='units'){
                g.subject=index(g.subject);
                if(g.protect!=null)g.protect=index(g.protect);
                if(g.source!=null)g.source=index(g.source);
                for(const step of guideTargets(g)) step.subject=index(step.subject);
            }
        }
    }
    function canMove(section,i,direction) {
        const to=i+direction;
        if(to<0||to>=data[section].length)return false;
        if(section!=='goals')return true;
        // A trigger may only reference an earlier objective.
        return data.goals[Math.max(i,to)].after!==Math.min(i,to);
    }
    function focalPoint(){
        const {section,i}=selected;
        if(section==='settings')return data;
        if(section==='water'){
            const r=data.water[i];
            return {x:r.x+r.w/2,y:r.y+r.h/2};
        }
        const row=data[section][i];
        if(section!=='goals'||config.areas.includes(row.rule)||row.directed)return row;
        if(config.targeted.includes(row.rule)||idleQueue(row))return data.units[row.subject];
        return data.units.find(u=>u.kind===(row.rule==='home'?'town_center':config.producers?.[row.key]));
    }
    function move(section,i,direction){
        if(!canMove(section,i,direction))return;
        const rows=data[section],to=i+direction;
        record();
        [rows[i],rows[to]]=[rows[to],rows[i]];
        remap(section,j=>j===to?i:j===i?to:j);
        select(section,to);
    }
    function add(section, item) {
        record();
        const copy=structuredClone(item);
        if(section==='bookmarks')data.bookmarks??=[];
        if(section==='goals' && copy.rule==='camera')setCameraSlot(copy,freeCameraSlot());
        data[section].push(copy);
        select(section,data[section].length-1);
        if (section==='units') arm('unit');
        if (section==='bookmarks') arm('view');
    }
    function remove(section,i) {
        if(section==='units'){
            const target=data.goals.find(g=>g.source===i||g.protect===i||((config.targeted.includes(g.rule)||idleQueue(g))&&g.subject===i));
            if(target)return say('Change the placement for “'+target.title+'” first.');
            const guided=data.goals.find(g=>guideTargets(g).some(step=>step.subject===i));
            if(guided)return say('Change the guidance for “'+guided.title+'” first.');
        }
        if (section==='goals' && data.goals.some(g=>g.after===i)) return say('Change the dependent objective’s trigger first.');
        record();
        data[section].splice(i,1);
        remap(section,j=>j===i?0:j-Number(j>i));
        if(section==='bookmarks' && !views().length) delete data.bookmarks;
        select('settings',0);
    }
    const markerNames = {camera:'starting camera',view:'saved view',unit:'placement',dest:'raid destination',alt:'second target',goal:'objective'};
    function help(text) {
        const hint=el('.help');
        hint.textContent=text || (mode==='water'?'Drag from corner to corner to draw water. Esc cancels.':mode?'Click to place the '+markerNames[mode]+'. Esc cancels.':'Drag markers to move them. Scroll to zoom. Drag empty ground to pan.');
    }
    function arm(type) {
        mode=mode===type?'':type;
        for(const b of root.querySelectorAll('[data-place]')){
            b.classList.toggle('arm',b.dataset.place===mode);
            b.setAttribute('aria-pressed',String(b.dataset.place===mode));
        }
        el('canvas').style.cursor=mode?'crosshair':'grab';
        help();
    }
    function render() {
        el('header input').value=data.title;
        renderList();
        const {section,i}=selected;
        const pane=el('.inspect');
        pane.replaceChildren();
        const current=section==='settings'?data:data[section][i];
        node('h2',pane,section==='water'?'Water '+(i+1):section==='settings'?'Scenario':section==='bookmarks'?'Saved camera view':section==='units'?'Placement '+(i+1):'Objective '+(i+1));
        const form=node('div',pane,null,'form');
        const foot=['archer','crossbowman','handcannoneer'];
        const soldiers=[...foot,'knight','horseman','spearman','manatarms','scout'];
        const tactics={
            kite:[foot,'Retreat between shots'],
            flank_spears:[['horseman','knight'],'Ride around spears'],
            withdraw_wounded:[soldiers,'Pull back wounded troops'],
            aim_clusters:[['mangonel'],'Aim at groups']
        };
        const optional=['windup',...Object.keys(tactics)];
        function field(key,title,options=null,min=0,max=4200,wide=false) {
            const row=node('label',form,title,wide||options?'wide':'');
            const input=node(options==='text'?'input':options==='long'?'textarea':options?'select':'input',row);
            input.name=key;
            if(options==='long'||options==='text') input.maxLength=max;
            else if(options){
                for(const [k,value] of Object.entries(options)) {
                    const opt=node('option',input,value);
                    opt.value=k;
                }
            } else {
                input.type='number';input.min=min;input.max=max;input.step=1;
            }
            const selectField=typeof options==='object' && options!==null;
            input.value=String(current[key]??(key==='role'?'raid':['source','protect'].includes(key)?-1:key==='lethal'||optional.includes(key)?false:key==='terrain'?'land':['flank','directed','decision','working','precise','match_training'].includes(key)?false:options?'':0));
            const set=()=>{
                const original=current[key];
                if(!options) {
                    if(!Number.isFinite(input.valueAsNumber))return;
                    current[key]=Math.round(Math.max(min,Math.min(max,input.valueAsNumber)));
                } else if(optional.includes(key)){
                    if(input.value==='true')current[key]=true;
                    else delete current[key];
                } else if(['lethal','flank','enemy','vary','directed','decision','working','precise','match_training'].includes(key)) current[key]=input.value==='true';
                else if(key==='hunt'&&!input.value)delete current.hunt;
                else if(['source','protect'].includes(key) && input.value==='-1')delete current[key];
                else if(['subject','after','slot','protect','source'].includes(key)) current[key]=Number(input.value);
                else {
                    // The shared file format allows a single line per field.
                    current[key]=input.value.replace(/[\r\n\t]+/g,' ');
                    if(input.value!==current[key])input.value=current[key];
                }
                if(original===current[key])return;
                if(key==='x'||key==='y')syncView(current);
                if(key==='slot' && current.rule==='camera')setCameraSlot(current,current.slot,original);
                if(key==='slot' && section==='bookmarks'){
                    const linked=cameraGoal(original);
                    if(linked)setCameraSlot(linked,current.slot);
                }
                if(key==='lethal'&&!current.lethal){
                    delete current.windup;
                    for(const u of current.units)for(const t in tactics)delete u[t];
                }
                if(['kind','role','enemy'].includes(key))for(const t in tactics)delete current[t];
                if(key==='terrain'){
                    if(current.terrain==='mixed')current.water??=[];
                    else delete current.water;
                }
                if(key==='role'){
                    if(current.role==='worker')current.kind='villager';
                    if(current.role==='structure')current.kind='outpost';
                    if(['raid','guard'].includes(current.role)&&!config.army.includes(current.kind))current.kind='horseman';
                    if(current.role!=='raid'){current.extra=0;current.late=0;current.flank=false;delete current.lead;delete current.hunt;current.speed=0}
                    if(current.role==='structure')current.count=1;
                }
                if(key==='role'||key==='kind'||key==='enemy')delete current.occupants;
                if(key==='enemy' && current.enemy){
                    if(!config.army.includes(current.kind)) current.kind='horseman';
                    current.hp=100; current.group=0;
                    delete current.working;
                    delete current.post;
                    if(current.tx===current.x && current.ty===current.y) current.tx=current.x<2100?current.x+700:current.x-700;
                }
                if(key==='kind'){
                    if(config.buildings.includes(current.kind)){current.count=1;delete current.post}
                    if(current.kind!=='villager')delete current.working;
                }
                if(key==='enemy'&&!current.enemy){delete current.role;current.extra=0;current.late=0;current.flank=false;delete current.lead;delete current.hunt}
                if(key==='count'&&current.enemy){
                    current.extra=Math.min(16-current.count,current.extra||0);
                    const extras=el('[name=extra]');if(extras){extras.max=16-current.count;extras.value=current.extra}
                }
                if(key==='precise' && !current.precise && current.rule==='destroy')delete current.source;
                if(current.rule==='reinforce'&&key==='subject'&&current.source===current.subject)delete current.source;
                if(key==='precise' && current.precise && current.rule==='queue'){
                    const idle=data.units.findIndex(u=>u.kind==='town_center' && !u.at);
                    if(idle>=0)current.subject=idle;
                }
                if(key==='key' && ['queue','produce'].includes(current.rule)){delete current.precise;if(config.producers?.[current.key]==='university')current.count=1}
                if(key==='rule' && current.rule!==original){
                    delete current.precise;
                    delete current.directed;
                    delete current.recover;
                    delete current.protect;delete current.source;
                    if(['destroy','escape'].includes(current.rule))current.count=1;
                    if(current.rule==='kite')current.count=3;
                    current.idle=0;
                    if(current.rule==='camera')setCameraSlot(current,freeCameraSlot(current));
                    if(current.title===config.rules[original] || !current.title) current.title=config.rules[current.rule];
                    if(['build','relocate'].includes(current.rule)) current.key=current.rule==='build'?'house':'mill';
                    if(['queue','produce','priority','block'].includes(current.rule)) current.key={priority:config.products.at(-1),block:'train_spearman'}[current.rule]||'train_villager';
                    const eligible = choices(current.rule);
                    if(!(current.subject in eligible)) current.subject=Number(Object.keys(eligible)[0]||0);
                }
                if(current.rule==='block' && ['rule','subject'].includes(key)){
                    const products=blockedProducts();
                    if(products.length&&!products.includes(current.key))current.key=products[0];
                }
            };
            if(selectField) {
                input.onchange=()=>{
                    edit(input,set);
                    change=null;
                    render();
                    el('.inspect [name='+key+']')?.focus({preventScroll:true});
                };
            } else {
                input.oninput=()=>{
                    edit(input,set);
                    if(key==='hint'&&input.value.length===max) say('Hint limit reached. Check the last hotkey.');
                    if(key==='title'||(section==='units'&&['at','count'].includes(key)))renderList();
                };
                input.onblur=()=>{
                    if(!options)input.value=current[key];
                    change=null;
                };
            }
        }
        const choices=rule=>Object.fromEntries(data.units.flatMap((u,j)=>{
            if(['land','embark'].includes(rule)&&(config.buildings.includes(u.kind)||config.ships.includes(u.kind)))return [];
            if(rule==='escape'&&!config.army.includes(u.kind))return [];
            if(rule==='surround'&&!foot.includes(u.kind))return [];
            if(rule==='bait'&&u.kind!=='scout'&&!foot.includes(u.kind))return [];
            if(rule==='reinforce'&&!soldiers.includes(u.kind))return [];
            if(rule==='kite'&&!foot.includes(u.kind))return [];
            if(rule==='heal'&&!soldiers.includes(u.kind))return [];
            if(rule==='brace'&&u.kind!=='spearman')return [];
            if(rule==='dodge'&&config.buildings.includes(u.kind))return [];
            if(u.enemy && !['destroy','surround'].includes(rule) && (u.role||'raid')!=='raid')return [];
            const enemy=['surround','destroy','defend','route','counter','adapt','garrison'].includes(rule);
            if(['hold','recall'].includes(rule)&&config.buildings.includes(u.kind))return [];
            const kinds={staff:['town_center'],escort:config.siege||['siege','ram','mangonel'],shelter:['villager'],relocate:['villager'],scout:['scout'],withdraw:config.military||config.army,attack:config.army,block:['stable','barracks','archery_range'],counter:config.counters,adapt:config.counters}[rule];
            if(u.at && ['block','relocate'].includes(rule))return [];
            return u.enemy===enemy && (!kinds||kinds.includes(u.kind))?[[j,label(u,j)]]:[];
        }));
        const blockedProducts=()=>({
            barracks:['train_spearman','train_manatarms'],archery_range:['produce_archer'],stable:['produce_knight','produce_horseman']
        })[data.units[current.subject]?.kind]||[];
        const opts=values=>Object.fromEntries(values.map(v=>[v,names(v)]));
        const mapButton=(title,key)=>{
            const b=button(form,title,()=>arm(key),'wide');
            b.dataset.place=key;
        };
        const xy=(a,b)=>{field(a,'X');field(b,'Y')};
        if(section==='settings'){
            field('description','Brief','long',0,180);
            field('terrain','Map',{land:'Land',mixed:'Land and water',water:'Water'});
            if(current.terrain==='mixed')node('small',form,'Add water on the left. Place docks within 75 units of shore.','wide');
            field('lethal','Combat',{false:'Practice · raiders retreat',true:'Live · units can die'});
            if(current.lethal)field('windup','Ranged infantry and mangonels',{false:'Instant release',true:'Aim before firing'},0,0,true);
            if(!current.lethal && current.units.some(u=>u.enemy && (u.role||'raid')!=='raid'))
                node('small',form,'Switch to live combat to use guards, workers or enemy buildings.','wide danger');
            field('repeats','Attempts',null,1,20);
            const testSet=button(form,'Test set',()=>finish('test_set',state()),'test-set');
            testSet.style.alignSelf='end';
            testSet.disabled=current.repeats<2;
            form.querySelector('[name=repeats]').addEventListener('input',()=>testSet.disabled=current.repeats<2);
            field('match_training','Unit training time',{false:'Practice (4 s)',true:'AoE IV base times'});
            if(current.match_training) node('small',form,'Check deadlines after changing training times. Research still takes 4 s.','wide');
            field('vary','On repeat',{false:'Same setup',true:'Vary setup'});
            if(current.vary) {
                field('mix','Variation',{'':'Placement and timing',wings:'Switch left and right',fronts:'Switch battlefronts',approach:'Change raid direction',withdraw:'Move the injured knight',escort:'Change escort route',counters:'Change attackers',views:'Change camera locations',base:'Switch base layout'});
                if(data.goals.length===1 && data.goals[0].rule==='withdraw'){
                    field('decision','Knight encounters',{false:'Practise withdrawal',true:'Choose whether to fight or retreat'});
                    if(current.decision) {
                        const rows=data.units.filter(u=>!u.at);
                        const injured=data.units[data.goals[0].subject];
                        if(injured?.kind!=='knight' || injured.at || rows.filter(u=>!u.enemy&&u.kind==='knight').length<2 || rows.filter(u=>u.enemy).length!==1)
                            node('small',form,'Start with one injured knight, another knight formation and one enemy raid.','wide danger');
                        else node('small',form,'After the first attempt, face injured riders, spearmen or archers. Use five attempts to see each choice.','wide');
                    }
                }
            }
            node('small',form,'Set a spawn radius to vary positions. Raids can also vary in size and timing.','wide');
            mapButton('Place starting camera','camera');xy('x','y');
            node('p',pane,'Changes stay in this draft until you save. Test returns here without adding a run to History.');
        } else if(section==='water'){
            mapButton('Draw water on map','water');
            xy('x','y');
            field('w','Width',null,32,4200);
            field('h','Height',null,32,4200);
            node('small',form,'X and Y mark the top left. Overlap regions to join waterways.','wide');
        } else if(section==='bookmarks'){
            const available=slots().filter(n=>current.slot===n || (!bookmark(n)&&!cameraGoal(n)));
            field('slot','Camera slot',Object.fromEntries(available.map(n=>[n,'View '+n])));
            mapButton('Place saved view','view');xy('x','y');
            const goal=cameraGoal(current.slot);
            if(goal)node('small',form,'Linked to “'+goal.title+'”. Moving this view also moves the objective.','wide');
        } else if(section==='units'){
            field('enemy','Side',{false:'Player',true:'Enemy'});
            const role=current.role||'raid';
            if(current.enemy){
                field('role','Behavior',{raid:'Advance on a target',guard:'Guard this position',worker:'Flee to shelter',structure:'Building'});
                if(role!=='raid'&&!data.lethal)node('small',form,'Enable live combat in Brief and camera.','wide danger');
            }
            const kinds={structure:config.buildings,worker:['villager'],guard:config.army,raid:config.army};
            field('kind','Unit or building',opts(current.enemy?kinds[role]:[...config.people,...config.buildings]));
            if(current.enemy&&data.lethal&&['guard','raid'].includes(role)){
                for(const [key,[kinds,label]] of Object.entries(tactics))
                    if(kinds.includes(current.kind))field(key,label,{false:'Off',true:'On'});
            }
            if(role==='structure' && current.kind==='outpost')field('occupants','Garrisoned defenders',null,0,5,true);
            const stats=config.stats[current.kind];
            if(stats) {
                const facts=[stats.hp+' HP'];
                if(stats.speed) facts.push(stats.speed+' tiles/s');
                if(data.match_training && stats.speed) facts.push(stats.seconds+' s to train');
                if(stats.damage && !['ram','keep'].includes(current.kind)) facts.push(stats.damage+' damage every '+stats.interval+' s');
                node('small',form,facts.join(' · '),'wide');
            }
            if(!current.enemy && current.kind==='villager') field('working','Starting task',{false:'Idle',true:'Gathering'});
            if(!current.enemy && !config.buildings.includes(current.kind)) {
                field('post','Guard radius (0 = off)',null,0,600,true);
                if(current.post)node('small',form,'Keep half this group here during healing, defense, escort, scouting, capture or transport.','wide');
            }
            if(!config.buildings.includes(current.kind)) field('count','Units',null,1,16);
            field('at','Arrive at (s)',null,0,120);
            field('hp','Health (%)',null,current.enemy&&!data.lethal?66:15,100);
            field('spread','Spawn radius',null,0,600);
            if(!current.enemy) field('group','Control group (0 = none)',null,0,9,true);
            mapButton('Place on map','unit');xy('x','y');
            if(current.enemy && role==='raid') {
                if(data.lethal || current.hunt) field('hunt','Attack first',{'':'Nearby threats','workers':'Villagers and traders','siege':'Siege engines','ranged':'Ranged infantry'});
                field('lead','Warning before advance (s)',null,0,60,true);
                field('speed','Custom speed (0 = unit speed)',null,0,300,true);
                field('extra','Extra units (max)',null,0,Math.max(0,16-current.count));
                field('late','Extra delay (s)',null,0,20);
                field('flank','Target',{false:'Fixed destination',true:'Less defended of two locations'});
                mapButton('Place raid destination','dest');xy('tx','ty');
                if(current.flank){mapButton('Place second target','alt');xy('altx','alty')}
            }
        } else {
            field('rule','Success condition',config.rules);
            field('title','Objective title','text',0,48);
            const rule=current.rule;
            if(config.targeted.includes(rule)){
                const list=choices(rule);
                if(Object.keys(list).length) {
                    field('subject','Placement',list);
                    if(!(current.subject in list))node('small',form,'Choose a matching placement.','wide danger');
                    else if(rule==='withdraw' && (data.units[current.subject].count>1||data.units[current.subject].hp>=50))
                        node('small',form,'Choose one unit with less than 50% health.','wide danger');
                }
                else node('p',form,'Add a matching placement to use this rule.','wide danger');
            }
            if(['surround','bait','reinforce'].includes(rule)){
                if(!data.lethal)node('small',form,'Enable live combat in Brief and camera.','wide danger');
                const instructions={
                    surround:'Give two melee groups separate attack or attack-move orders. Hit from opposite sides within two seconds.',
                    bait:'Let cavalry charge the selected group, then pull it behind your spears. Stop or hold the spears before impact.',
                    reinforce:'Move the reinforcements to the front and add them to its control group. Keep both groups alive and together for a second.'
                };
                node('small',form,instructions[rule],'wide');
            }
            if(rule==='kite'){
                field('count','Consecutive volleys',null,2,8,true);
                if(!data.windup)node('small',form,'Enable live combat and aiming in Brief and camera.','wide danger');
                node('small',form,'Fire, move back at least half a tile and fire again. Keep the group alive.','wide');
            }
            if(rule==='heal')node('small',form,'Choose one soldier below half health. Pull them back two tiles for 10 HP of healing from a monk.','wide');
            if(['dodge','brace'].includes(rule)){
                if(!data.lethal)node('small',form,'Enable live combat in Brief and camera.','wide danger');
                node('small',form,rule==='dodge'
                    ? 'Move after an enemy mangonel fires. Everyone in the group must escape the blast.'
                    : 'Move or stop your spearmen to intercept a charging knight or horseman. Keep the group alive.','wide');
            }
            if(['destroy','escape'].includes(rule)){
                const size=data.units[current.subject]?.count||1;
                field('count',rule==='escape'?'Survivors required':'Targets required',null,1,size,true);
                if(!data.lethal)node('small',form,'Enable live combat in Brief and camera.','wide danger');
                if(rule==='destroy')field('protect','Keep alive',{'-1':'No restriction',...Object.fromEntries(data.units.flatMap((u,j)=>u.enemy||u.at?[]:[[j,label(u,j)]]))});
                else node('small',form,'Strike an enemy, then pull back 350 units and stay clear of enemy fire for one second.','wide');
            }
            const conditions={reinforce:'Reinforcements must take no damage',destroy:'Require a direct attack order',counter:'Counter at least half the raiders',adapt:'Counter at least half the raiders',priority:'Vary armor or weapon choice',hold:'Check the site and leave the other squad',scout:'Send only this scout',shelter:'Keep other crews working',relocate:'Keep other crews working',staff:'Keep rallies separate',build:'Require builders to arrive',landmark:'Require builders to arrive',camera:'Check the threatened site'};
            if(rule==='queue' && current.key==='train_villager')conditions.queue='Use only the idle Town Center';
            if(rule==='produce' && ['train_villager','train_spearman'].includes(current.key))conditions.produce=data.goals.length===1?'Start at the population limit':'Start blocked when isolated';
            if(conditions[rule]) field('precise',conditions[rule],{false:'Off',true:'On'});
            if(rule==='reinforce'){
                const escorts=data.units.flatMap((u,j)=>u.enemy||j===current.subject||!['knight','horseman','scout','spearman','manatarms'].includes(u.kind)?[]:[[j,label(u,j)]]);
                field('source','Melee escort',{'-1':'Optional',...Object.fromEntries(escorts)},0,0,true);
                if(current.source!=null)node('small',form,'Order the escort to intercept an enemy within five tiles of the reinforcements.','wide');
            }
            if(rule==='destroy' && current.precise){
                const shooters=[...config.army,'villager','town_center','outpost','keep','ram'];
                field('source','Direct hit from',{'-1':'Any attacker',...Object.fromEntries(data.units.flatMap((u,j)=>!u.enemy&&shooters.includes(u.kind)?[[j,label(u,j)]]:[]))});
            }
            if(['landmark','build'].includes(rule) && current.precise)field('count','Maximum builders',null,1,16,true);
            if(idleQueue(current)){
                const towns=Object.fromEntries(data.units.flatMap((u,j)=>u.kind==='town_center' && !u.at?[[j,label(u,j)]]:[]));
                field('subject','Idle Town Center',towns);
                if(!(current.subject in towns))node('small',form,'Choose a Town Center present at the start.','wide danger');
            }
            if(rule==='camera'){
                const available=slots().filter(n=>current.slot===n||!cameraGoal(n));
                field('slot','Camera slot',Object.fromEntries(available.map(n=>[n,'View '+n+(bookmark(n)?' · saved':'')])));
                if(bookmark(current.slot))node('small',form,'Moving this objective also moves its saved view.','wide');
            } else if(config.grouped.includes(rule)) field('slot','Control group',null,1,9);
            if(['priority','block','queue','produce'].includes(rule)){
                let products=config.products;
                if(rule==='priority') products=products.slice(-4);
                if(rule==='block') products=blockedProducts();
                field('key','Unit or research',Object.fromEntries(products.map(p=>[p,(p.startsWith('tech_')?'Upgrade · ':'')+names(p)])));
                const producer=config.producers?.[current.key];
                if(producer==='university')node('small',form,'One-time research · '+(data.match_training?'90 s':'4 s'),'wide');
                if(producer && !data.units.some(u=>!u.enemy&&u.kind===producer) && !data.goals.some(g=>g.rule==='build'&&g.key===producer))
                    node('small',form,'Requires a '+names(producer)+'. Place one or build it during the scenario.','wide');
                if(rule==='block' && products.length && !products.includes(current.key))
                    node('small',form,'Choose a unit trained by this building.','wide danger');
            }
            if(['queue','produce','staff','block'].includes(rule)) field('count',rule==='block'?'Count per queue':'Count',null,1,config.producers?.[current.key]==='university'?1:20);
            if(rule==='produce') field('idle','TC idle limit (s, 0 = off)',null,0,60);
            if(['build','relocate'].includes(rule)) field('key','Building',opts(rule==='relocate'?['mill','lumber_camp','mining_camp']:config.buildings));
            if(i) field('after','Starts after',{'-1':'Scenario starts',...Object.fromEntries(data.goals.slice(0,i).map((g,j)=>[j,g.title]))});
            field('at','Delay (s)',null,0,120);field('limit','Time allowed (s)',null,1,180);
            if(rule==='recall')field('directed','Order destination',{false:'Any direction',true:'Towards a target'});
            if(['defend','route','garrison'].includes(rule)) field('recover','Workers back on task (0 = off)',null,0,16,true);
            const area=config.areas.includes(rule)||(rule==='recall'&&current.directed);
            if(area) { mapButton('Place objective','goal');xy('x','y') }
            if(area||['defend','route','garrison'].includes(rule)) field('radius',rule==='defend'?'Breach radius':'Radius',null,50,600);
            if(['scout','hold','escort','relocate'].includes(rule)) field('hold',rule==='escort'?'Exposure (s)':'Hold (s)',null,1,15);
            field('hint','Optional hint','long',0,140);
            window.renderGuide?.({form,goal:current,data,actions:config.actions,node,button,edit,record,render,label,say});
        }
        if(section==='goals' && data.goals.length>1){
            button(form,'Isolate this objective',()=>finish('isolate:'+i,state()),'wide');
        }
        if(section!=='settings'){
            const actions=node('div',pane,null,'bar');
            if(section!=='bookmarks'&&section!=='water'){
                for(const dir of [-1,1]){
                    const b=button(actions,dir<0?'↑':'↓',()=>move(section,i,dir),'reorder');
                    const label='Move '+(section==='goals'?'objective':'placement')+(dir<0?' up':' down');
                    b.title=label;
                    b.setAttribute('aria-label',label);
                    b.disabled=!canMove(section,i,dir);
                }
                button(actions,'Duplicate',()=>add(section,current)).disabled=data[section].length>=(section==='goals'?6:32);
            }
            let removeLabel='Remove';
            if(section==='bookmarks'){
                if(cameraGoal(current.slot))removeLabel='Use objective position';
                else if(usesSites()&&current.slot<=2)removeLabel='Restore site position';
            }
            button(actions,removeLabel,()=>remove(section,i),'danger');
        }
        arm('');draw();
        if(!root.contains(document.activeElement))root.focus({preventScroll:true});
    }
    function renderList() {
        const nav=el('nav');
        const scroll=nav.scrollTop;
        nav.replaceChildren();
        const pick=(title,section,i)=>button(nav,title,()=>select(section,i),selected.section===section&&selected.i===i?'active':'');
        node('h2',nav,'Scenario editor');
        pick('Brief and camera','settings',0);
        if(data.terrain==='mixed'){
            node('h2',nav,'Water');
            (data.water||[]).forEach((r,i)=>pick('Water '+(i+1),'water',i));
            button(nav,'+ Add water',()=>{
                add('water',{x:1800,y:0,w:600,h:4200});
                arm('water');
            },'new').disabled=(data.water||[]).length>=24;
        }
        node('h2',nav,'Units and buildings');
        data.units.forEach((u,i)=>pick(label(u,i),'units',i).title=label(u,i));
        button(nav,'+ Add placement',()=>add('units',config.unit),'new').disabled=data.units.length>=32;
        node('h2',nav,'Objectives');
        data.goals.forEach((g,i)=>{
            const b=pick((i+1)+'. '+g.title,'goals',i);
            b.title=g.title;
            b.style.whiteSpace='normal';
            b.style.overflowWrap='anywhere';
        });
        button(nav,'+ Add objective',()=>add('goals',config.goal),'new').disabled=data.goals.length>=6;
        node('h2',nav,'Saved camera views');
        views().forEach((b,i)=>pick('View '+b.slot,'bookmarks',i));
        const defaults=siteViews();
        if(defaults.length){
            const desc=defaults.map(b=>'View '+b.slot+' · '+b.x+', '+b.y).join(' / ');
            node('small',nav,desc);
            button(nav,defaults.length===2?'Save both views':'Save view '+defaults[0].slot,()=>{
                record();
                const index=views().length;
                data.bookmarks=views().concat(defaults);
                select('bookmarks',index);
            },'new');
        }
        for(const [i,g] of data.goals.entries()) {
            if(g.rule!=='camera'||bookmark(g.slot)||defaults.some(b=>b.slot===g.slot))continue;
            button(nav,'View '+g.slot+' · Objective '+(i+1),()=>select('goals',i));
        }
        const slot=slots().find(n=>!bookmark(n)&&!cameraGoal(n)&&!defaults.some(b=>b.slot===n));
        button(nav,'+ Add view',()=>add('bookmarks',{slot,x:data.x,y:data.y}),'new').disabled=!slot;
        nav.scrollTop=scroll;
        const active=nav.querySelector('.active');
        if(active) {
            const row=active.getBoundingClientRect(),box=nav.getBoundingClientRect();
            if(row.top<box.top)nav.scrollTop+=row.top-box.top;
            if(row.bottom>box.bottom)nav.scrollTop+=row.bottom-box.bottom;
        }
    }
    function geometry() {
        const c=el('canvas');
        const w=c.clientWidth,h=c.clientHeight;
        const k=Math.min(w/4200,h/2856)*scale*.97;
        const at=(x,y)=>[w/2+(x-center[0])*k,h/2+(y-center[1])*k*.68];
        const world=(x,y)=>[Math.round((x-w/2)/k+center[0]),Math.round((y-h/2)/(k*.68)+center[1])];
        return {c,w,h,k,at,world};
    }
    function draw() {
        if(!root)return;
        const {c,w,h,k,at}=geometry();
        const ctx=c.getContext('2d');
        c.width=w*devicePixelRatio;c.height=h*devicePixelRatio;ctx.scale(devicePixelRatio,devicePixelRatio);
        ctx.lineWidth=1.3;
        ctx.font='bold 12px Manrope,sans-serif';ctx.textAlign='center';ctx.textBaseline='middle';
        const ring=(x,y,r,color)=>{ctx.beginPath();ctx.ellipse(...at(x,y),r*k,r*k*.68,0,0,2*Math.PI);ctx.strokeStyle=color;ctx.stroke()};
        const a=at(0,0);
        ctx.fillStyle=data.terrain==='water'?'#1a4056':'#243e37';ctx.fillRect(...a,4200*k,2856*k);
        if(data.terrain==='mixed')for(const [i,r] of (data.water||[]).entries()){
            ctx.fillStyle='#185474';
            ctx.fillRect(...at(r.x,r.y),r.w*k,r.h*k*.68);
            if(selected.section==='water'&&i===selected.i){
                ctx.strokeStyle='#f5cc82';
                ctx.strokeRect(...at(r.x,r.y),r.w*k,r.h*k*.68);
            }
        }
        const path=(pts,color,width=1)=>{
            ctx.beginPath();ctx.moveTo(...at(...pts[0]));
            for(const p of pts.slice(1))ctx.lineTo(...at(...p));
            ctx.strokeStyle=color;ctx.lineWidth=width;ctx.stroke();ctx.lineWidth=1.4;
        };
        for(let i=0;i<=4200;i+=300){
            path([[0,i],[4200,i]],'#ffffff0e');path([[i,0],[i,4200]],'#ffffff0e');
        }
        if (!data.terrain||data.terrain==='land') path([[0,2200],[900,2100],[1490,1860],[2010,1320],[2350,850],[2700,1140],[3100,1800],[3300,2750],[2750,2700],[1870,2510],[900,2100]],'#beac7544',5);
        if (!data.terrain||data.terrain==='land') for(const [x,y,t] of [[2350,850,'North'],[3300,2750,'East']]){
            ring(x,y,155,'#ddce9177');ctx.fillStyle='#dfd3a9';ctx.fillText(t,...at(x,y-285));
        }
        handles=[];
        const dot=(obj,section,i,type,text,color)=>{
            const [x,y]=at(...coords(obj,type));
            handles.push({section,i,type,text,color,x,y,obj,index:handles.length,active:section===selected.section&&i===selected.i});
        };
        const paint=({x,y,active,color,text})=>{
            const radius=active?15:12;
            ctx.beginPath();ctx.arc(x,y,radius,0,2*Math.PI);ctx.fillStyle=color;ctx.fill();
            ctx.strokeStyle=active?'#ffe39d':'#0c232e';ctx.lineWidth=active?3:1.4;ctx.stroke();ctx.lineWidth=1.4;
            ctx.fillStyle='#f7faf7';ctx.fillText(text,x,y);
        };
        const view=selected.section==='bookmarks'?views()[selected.i]:data;
        const pos=at(view.x,view.y);
        ctx.strokeStyle='#efbf73';ctx.setLineDash([6,5]);ctx.strokeRect(pos[0]-720*k,pos[1]-450*k,1440*k,900*k);ctx.setLineDash([]);
        if(selected.section==='settings')dot(data,'settings',0,'camera','C','#65532f');
        views().forEach((b,i)=>dot(b,'bookmarks',i,'view','V'+b.slot,'#65532f'));
        data.goals.forEach((g,i)=>{
            if(selected.section==='goals'&&i===selected.i){
                const target=data.units[g.subject];
                if(target && (config.targeted.includes(g.rule)||idleQueue(g))){
                    ring(target.x,target.y,20/k,'#efbf73');
                    if(target.enemy&&['defend','route','garrison'].includes(g.rule)){
                        ring(target.tx,target.ty,g.radius,'#f9ce79');
                        if(target.flank)ring(target.altx,target.alty,g.radius,'#f9ce79');
                    }
                }
            }
            if(!config.areas.includes(g.rule)&&!(g.rule==='recall'&&g.directed))return;
            ring(g.x,g.y,g.radius,'#f9ce79');
            dot(g,'goals',i,'goal','G'+(i+1),'#604b26');
        });
        data.units.forEach((u,i)=>{
            if(u.enemy&&(u.role||'raid')==='raid'){
                path([[u.x,u.y],[u.tx,u.ty]],'#f88c74',2);
                const [a,b]=at(u.x,u.y),[p,q]=at(u.tx,u.ty);
                if(Math.hypot(p-a,q-b)>40){
                    ctx.save();ctx.translate(.4*a+.6*p,.4*b+.6*q);ctx.rotate(Math.atan2(q-b,p-a));
                    ctx.fillStyle='#ffb396';ctx.beginPath();ctx.moveTo(7,0);ctx.lineTo(-5,-5);ctx.lineTo(-5,5);ctx.fill();ctx.restore();
                }
                if(u.flank)path([[u.x+u.altx-u.tx,u.y+u.alty-u.ty],[u.altx,u.alty]],'#d0927f',1.5);
                if(selected.section==='units'&&selected.i===i){
                    dot(u,'units',i,'dest','×','#b44839');
                    if(u.flank)dot(u,'units',i,'alt','×','#a5593e');
                }
            }
            if(u.spread)ring(u.x,u.y,u.spread,'#aac7bd8a');
            if(!u.enemy && u.post>0){
                ctx.setLineDash([4,4]);ring(u.x,u.y,u.post,'#93c7ff');ctx.setLineDash([]);
            }
            dot(u,'units',i,'unit',String(i+1),u.enemy?'#b54a3c':config.buildings.includes(u.kind)?'#305765':'#2b70a4');
        });
        // Paint the selected markers last, exactly once. The order below
        // also breaks ties between markers sharing an exact map coordinate.
        handles.sort((a,b)=>Number(a.active)-Number(b.active));
        handles.forEach(paint);
        el('.undo').disabled=!undo.length;el('.redo').disabled=!redo.length;
        el('.focus-map').disabled=!focalPoint();
        el('.zoom').textContent=Math.round(scale*100)+'%';
    }
    function fields(type){return type==='dest'?['tx','ty']:type==='alt'?['altx','alty']:['x','y']}
    function coords(obj,type){return fields(type).map(v=>obj[v])}
    function place(obj,type,x,y){
        fields(type).forEach((v,i)=>{obj[v]=Math.min(4200,Math.max(0,[x,y][i])); const input=el('[name='+v+']');if(input) input.value=obj[v]});
        if(type==='goal'||type==='view')syncView(obj);
        draw();
    }
    function zoom(next,x,y){
        const before=geometry().world(x,y);
        scale=Math.min(6,Math.max(1,next));
        const after=geometry().world(x,y);
        center=center.map((v,i)=>Math.min(4200,Math.max(0,v+before[i]-after[i])));
        if(scale===1) center=[2100,2100];
        draw();
    }
    function mapEvents(c){
        const hits=(x,y)=>{
            const distance=h=>Math.hypot(h.x-x,h.y-y);
            return handles.slice().reverse().filter(h=>distance(h)<17).sort((a,b)=>distance(a)-distance(b));
        };
        const describe=h=>h.type==='unit'?label(h.obj,h.i):markerNames[h.type]+(h.type==='camera'?'':' '+(h.type==='view'?h.obj.slot:h.i+1));
        const status=(type,xy)=>help('Placed '+markerNames[type]+' at '+xy.join(', ')+'.');
        c.onwheel=e=>{
            e.preventDefault();
            if(!drag)zoom(scale*(e.deltaY>0?.8:1.25),e.offsetX,e.offsetY);
        };
        c.onpointerdown=e=>{
            if(e.button!==0||drag)return;
            const x=e.offsetX,y=e.offsetY;
            if(mode){
                const xy=geometry().world(x,y);
                if(xy.some(n=>n<0||n>4200))return help('Choose a point inside the map. Esc cancels.');
                const target=selected.section==='settings'?data:data[selected.section][selected.i];
                if(mode==='water'){
                    c.setPointerCapture(e.pointerId);
                    drag={x,y,id:e.pointerId,water:target,origin:xy,prior:snapshot()};
                    return;
                }
                const type=mode;
                if(coords(target,type).some((n,i)=>n!==xy[i]))record();
                place(target,type,...xy);
                arm('');
                status(type,xy);
                return;
            }
            c.setPointerCapture(e.pointerId);
            const [h,...rest]=hits(x,y);
            drag={x,y,id:e.pointerId,start:center.slice(),h};
            if(h){
                // An ordinary click cycles a stack. A drag always moves the
                // nearest marker, including the selected one on an exact tie.
                const stack=rest.filter(o=>o.x===h.x&&o.y===h.y&&o.obj!==h.obj).sort((a,b)=>a.index-b.index);
                if(h.active)drag.next=stack.find(o=>o.index>h.index)||stack[0];
                if(!h.active)select(h.section,h.i);
                drag.prior=snapshot();
                help('Drag '+describe(h)+' to move it.'+(drag.next?' Click to select the marker underneath.':''));
            }
            c.style.cursor='grabbing';
        };
        c.onpointermove=e=>{
            if(!drag){
                const h=mode?null:hits(e.offsetX,e.offsetY)[0];
                c.style.cursor=mode?'crosshair':h?'grab':'move';
                if(h)help('Drag '+describe(h)+' to move it.');
                else help();
                return;
            }
            if(e.pointerId!==drag.id)return;
            const dx=e.offsetX-drag.x,dy=e.offsetY-drag.y;
            if(!drag.moved && Math.hypot(dx,dy)<3)return;
            drag.moved=true;
            if(drag.water){
                const [a,b]=drag.origin;
                const [p,q]=geometry().world(e.offsetX,e.offsetY).map(n=>Math.max(0,Math.min(4200,n)));
                const r=drag.water;
                r.x=Math.min(a,p,4168);r.y=Math.min(b,q,4168);
                r.w=Math.max(32,Math.max(a,p)-r.x);r.h=Math.max(32,Math.max(b,q)-r.y);
                for(const key of ['x','y','w','h'])el('[name='+key+']').value=r[key];
                draw();
            } else if(drag.h){
                const {h}=drag;
                place(h.obj,h.type,...geometry().world(h.x+dx,h.y+dy));
                help(describe(h)+' · '+coords(h.obj,h.type).join(', ')+' · Esc cancels');
            } else {
                const {k}=geometry();
                center=drag.start.map((v,i)=>Math.min(4200,Math.max(0,v-(i?dy/.68:dx)/k)));
                draw();
            }
        };
        c.onpointerleave=()=>{if(!drag)help()};
        function end(e){
            if(!drag||e.pointerId!==drag.id)return;
            const {h,next,prior,moved,start,id,water}=drag;
            drag=null;
            if(c.hasPointerCapture(id))c.releasePointerCapture(id);
            c.style.cursor='grab';
            help();
            if(water){
                if(e.type!=='pointerup')data=JSON.parse(prior.json);
                else if(moved)record(prior);
                render();
            } else if(e.type!=='pointerup'){
                if(h&&moved){data=JSON.parse(prior.json);render()}
                else {center=start;draw()}
            } else if(h&&moved&&prior.json!==state()){
                record(prior);
                draw();
                status(h.type,coords(h.obj,h.type));
            } else if(!moved&&next)select(next.section,next.i);
        }
        c.onpointerup=c.onpointercancel=c.onlostpointercapture=end;
    }
    function close(){
        observer?.disconnect();
        root?.remove();root=null;drag=null;
        game.focus();
    }
    function open(payload,callback){
        if(root)close();
        if(document.fullscreenElement)document.exitFullscreen().catch(()=>{});
        finish=callback;config=JSON.parse(payload);data=config.design;
        undo=[];redo=[];change=null;lastSaved=state();mode='';center=[2100,2100];scale=1;
        root=node('section',document.body);root.id='scenario-editor';
        const header=node('header',root);
        const back=()=>{if(lastSaved===state()||confirm('Discard your unsaved changes?'))finish('close','')};
        button(header,'‹ Scenarios',back);
        const title=node('input',header);title.maxLength=48;title.placeholder='Scenario title';title.setAttribute('aria-label','Scenario title');
        title.oninput=()=>edit(title,()=>{data.title=title.value});
        title.onblur=()=>{change=null};
        button(header,'Undo',()=>restore(undo,redo),'undo');
        button(header,'Redo',()=>restore(redo,undo),'redo');
        button(header,'Test',()=>finish('test',state()));
        if(config.editable)button(header,'Save a copy',()=>finish('copy',state()));
        button(header,config.editable?'Save changes':'Save scenario',()=>finish('save',state()),'primary');
        const body=node('div',root,null,'body');node('nav',body);
        const map=node('div',body,null,'map');
        const bar=node('div',map,null,'bar');
        node('span',bar,'●  Player').style.color='#93c7ff';
        node('span',bar,'●  Enemy').style.color='#ffab99';
        node('span',bar,'◎  Objective').style.color='#efbf73';
        node('span',bar,null,'spacer');
        const adjust=z=>()=>zoom(scale*z,c.clientWidth/2,c.clientHeight/2);
        const focus=button(bar,'⌖',()=>{
            const p=focalPoint();
            if(!p)return;
            center=[p.x,p.y];
            scale=Math.max(3,scale);
            draw();
        },'focus-map');
        focus.title='Zoom to selection';
        focus.setAttribute('aria-label',focus.title);
        button(bar,'−',adjust(.8));button(bar,'100%',()=>{center=[2100,2100];scale=1;draw()},'zoom');button(bar,'+',adjust(1.25));
        const c=node('canvas',node('div',map,null,'surface'));mapEvents(c);
        const hint=node('small',map,'','help');
        hint.style.minHeight='2.9em';
        node('aside',body,null,'inspect');
        const footer=node('footer',root);
        const file=node('input',footer);file.type='file';file.accept='.json';file.hidden=true;
        file.onchange=async()=>{
            const f=file.files[0];file.value='';
            if(!f)return;
            if(f.size>24000)return say('Choose a scenario smaller than 24 KB.');
            try{
                const source=await f.text();
                if(file.isConnected)finish('import',source);
            } catch {
                if(file.isConnected)say('Could not open the scenario.');
            }
        };
        button(footer,'Import file',()=>{if(lastSaved===state()||confirm('Replace the draft with an imported scenario?'))file.click()});
        button(footer,'Export file',()=>finish('export',state()));
        button(footer,'Copy link',()=>finish('share',state()));
        node('span',footer).setAttribute('role','alert');
        node('span',footer,null,'spacer');
        if(config.editable)button(footer,'Delete scenario',()=>{if(confirm('Delete this saved scenario? Completed runs will stay in History.'))finish('delete','')},'danger');
        // A canvas click can leave focus on the document body instead of the
        // dialog. Keep shortcuts in the editor while the map is active.
        root.tabIndex=-1;
        c.tabIndex=0;
        c.setAttribute('aria-label','Scenario map');
        for(const type of ['keydown','keyup','pointerdown','wheel','contextmenu']) root.addEventListener(type,e=>{
            e.stopPropagation();
            if(type!=='keydown')return;
            if(e.isComposing)return;
            const shortcut=e.ctrlKey||e.metaKey;
            const key=e.key.toLowerCase();
            if(e.key==='Escape'){
                e.preventDefault();
                if(drag)c.onpointercancel({pointerId:drag.id});
                else if(mode)arm('');
                else back();
            } else if(shortcut&&['s','z','y'].includes(key)){
                e.preventDefault();
                if(drag)return;
                if(key==='s'){if(!e.repeat)finish('save',state())}
                else if(key==='y'||e.shiftKey)restore(redo,undo);
                else restore(undo,redo);
            }
        });
        observer=new ResizeObserver(draw);observer.observe(c);
        select('settings',0);
        title.focus();
    }
    window.ScenarioEditor={
        open,close,say,
        suspend(){root.remove();game.focus()},
        resume(){document.body.append(root);root.focus();draw()},
        isolate(json){
            record();
            data=JSON.parse(json);
            select('settings',0);
            say('One objective, five attempts. Undo restores the full scenario.');
        },
        shared(){
            if(!location.hash.startsWith('#scenario='))return '';
            const hash=location.hash.slice(10);
            history.replaceState(null,'',location.pathname+location.search);
            if(hash.length>33000)return 'invalid';
            try{return new TextDecoder().decode(Uint8Array.from(atob(hash),ch=>ch.charCodeAt(0)))}catch{return 'invalid'}
        },
        async share(text){
            const link=location.origin+location.pathname+'#scenario='+btoa(String.fromCharCode(...new TextEncoder().encode(text)));
            try{await navigator.clipboard.writeText(link);say('Link copied.')}catch{prompt('Copy this scenario link',link)}
        },
        download(text){
            const a=document.createElement('a');
            a.href=URL.createObjectURL(new Blob([text],{type:'application/json'}));
            a.download='scenario.json';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),2000);
        }
    };
})();
