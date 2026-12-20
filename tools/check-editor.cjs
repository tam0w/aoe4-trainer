// NODE_PATH=.tools/node_modules CHROME=/path/to/chrome node tools/check-editor.cjs
// No exported game or server required. Only the editor may write a scenario.
// Rebuild the catalog from blank drafts using the controls a player has.
const {chromium}=require('playwright-core');
const {execFileSync}=require('node:child_process');
const {mkdtempSync,rmSync,writeFileSync,existsSync}=require('node:fs');
const {join}=require('node:path');
const {tmpdir}=require('node:os');
const assert=require('node:assert/strict');
const engine=process.env.GODOT||(existsSync('.tools/godot')?'.tools/godot':'godot');
const fixture=(...args)=>execFileSync(engine,['--headless','-s','tests/editor_fixture.gd','--',...args],{encoding:'utf8',timeout:15000});
async function test(browser) {
    const [config,designs]=JSON.parse(fixture().split('EDITOR_FIXTURE ')[1].split('\n')[0]);
    assert(designs.length>=38);
    const errors=[];
    const page=await browser.newPage({viewport:{width:1280,height:800}});
    page.on('pageerror',e=>errors.push(e.message));
    await page.setContent('<canvas id="canvas" tabindex="0"></canvas>');
    for(const file of ['editor','guide']){
        await page.addStyleTag({path:'web/'+file+'.css'});
        await page.addScriptTag({path:'web/'+file+'.js'});
    }
    await page.evaluate(config=>{
        const get=s=>document.querySelector('#scenario-editor '+s);
        const click=text=>{
            const b=[...document.querySelectorAll('#scenario-editor button')].find(b=>(b.getAttribute('aria-label')||b.textContent)===text);
            if(!b || b.disabled)throw Error('Missing action '+text);
            b.click();
        };
        let result;
        const open=(design=config.design)=>ScenarioEditor.open(JSON.stringify({...config,design}),(action,s)=>{if(action==='export')result=JSON.parse(s)});
        const read=()=>{result=null;click('Export file');return result};
        function set(selector,value){
            const e=get(selector);
            if(!e)throw Error('Missing field '+selector+' for '+value);
            const text=String(value);
            if(e.value===text&&e.type!=='number')return;
            e.value=text;
            if(e.value!==text)throw Error('Missing option '+selector+' = '+value);
            e.dispatchEvent(new Event(e.tagName==='SELECT'?'change':'input',{bubbles:true}));
            e.blur();
        }
        function fields(obj,keys){
            for(const k of keys.split(' '))if(k in obj)set('.inspect [name="'+k+'"]',obj[k]);
        }
        function step(row){
            click('+ Add step');
            fields({instruction:row.text},'instruction');
            set('.guide select[aria-label="Show until"]',row.until);
            if(['select','order'].includes(row.until))set('.guide select[aria-label="Guidance placement"]',row.subject);
            if(row.until==='command')set('.guide select[aria-label="Guidance command"]',row.command);
        }
        const nav=(section,i)=>{
            const h=[...document.querySelectorAll('#scenario-editor nav h2')].find(t=>t.textContent===section);
            let b=h.nextElementSibling;
            while(i-->0)b=b.nextElementSibling;
            b.click();
        };
        const objective=i=>nav('Objectives',i);
        const unit=i=>nav('Units and buildings',i);
        window.driver={open,click,read,set,fields,step,get,objective,unit,config};
    },config);
    const rebuilt=[];
    for(const d of designs){
        try {
            const [unchanged,copy]=await page.evaluate(d=>{
                const {open,click,read,set,fields,step,objective,unit,config}=driver;
                open(d);
                d.units.forEach((_,i)=>unit(i));
                d.goals.forEach((_,i)=>objective(i));
                const unchanged=read();
                open();
                set('header input',d.title);
                fields(d,'description repeats terrain lethal windup match_training vary mix x y');
                for(const r of d.water||[]){
                    click('+ Add water');
                    fields(r,'x y w h');
                }
                for(const b of d.bookmarks||[]){
                    click('+ Add view');
                    fields(b,'slot x y');
                }
                for(const u of d.units){
                    click('+ Add placement');
                    fields(u,'enemy role kind kite flank_spears withdraw_wounded aim_clusters occupants working post at hp spread x y');
                    if(!config.buildings.includes(u.kind))fields(u,'count');
                    if(u.enemy && (u.role||'raid')==='raid'){
                        fields(u,'hunt lead speed extra late flank tx ty');
                        if(u.flank)fields(u,'altx alty');
                    }else if(!u.enemy)fields(u,'group');
                }
                for(const [i,g] of d.goals.entries()){
                    click('+ Add objective');
                    fields(g,'rule title');
                    if(config.targeted.includes(g.rule))fields(g,'subject');
                    if(['priority','queue','block','produce','build','relocate'].includes(g.rule))fields(g,'key');
                    fields(g,'precise directed recover protect source');
                    if(g.rule==='queue'&&g.precise)fields(g,'subject');
                    if(config.grouped.includes(g.rule))fields(g,'slot');
                    if(i)fields(g,'after');
                    fields(g,'at limit hint');
                    if(config.areas.includes(g.rule)||g.directed)fields(g,'x y');
                    if(config.areas.includes(g.rule)||g.directed||['defend','route','garrison'].includes(g.rule))fields(g,'radius');
                    if(['kite','destroy','escape','staff','block','queue','produce'].includes(g.rule)||(['landmark','build'].includes(g.rule)&&g.precise))fields(g,'count');
                    if(g.rule==='produce')fields(g,'idle');
                    if(['hold','relocate','escort','scout'].includes(g.rule))fields(g,'hold');
                    for(const row of g.guide||[])step(row);
                }
                click('Brief and camera');
                fields(d,'decision');
                return [unchanged,read()];
            },d);
            assert.deepEqual(unchanged,d,'Browsing the editor changed the source');
            // A placement only needs a destination for a raid. Non-targeted
            // objectives ignore the placeholder subject in the v1 format.
            const active=doc=>{
                const out=structuredClone(doc);
                for(const u of out.units){
                    if(!u.enemy||(u.role||'raid')!=='raid'){delete u.tx;delete u.ty}
                    if(!u.flank){delete u.altx;delete u.alty}
                }
                for(const g of out.goals){
                    if(!config.targeted.includes(g.rule)&&!(g.rule==='queue'&&g.precise))delete g.subject;
                }
                return out;
            };
            assert.deepEqual(active(copy),active(d));
            rebuilt.push(copy);
        } catch(err){console.error(d.title);throw err}
    }
    const dir=mkdtempSync(join(tmpdir(),'editor-check-'));
    try{
        const path=join(dir,'rebuilt.json');
        writeFileSync(path,JSON.stringify(rebuilt));
        assert(fixture(path).includes('Validated '+designs.length+' scenarios.'));
    }finally{rmSync(dir,{recursive:true,force:true})}
    console.log('Rebuilt '+designs.length+' scenarios including '+rebuilt.reduce((sum,d)=>sum+d.goals.length,0)+' objectives from blank drafts. Runtime validation passed.');
    await page.evaluate(docs=>{
        const {open,click,read,step,get,fields,objective,unit}=driver;
        const check=(ok,msg)=>{if(!ok)throw Error(msg)};
        open();
        fields({lethal:true,windup:true},'lethal windup');
        click('+ Add placement');
        fields({enemy:true,kind:'knight',flank_spears:true,withdraw_wounded:true},'enemy kind flank_spears withdraw_wounded');
        check(read().units[0].flank_spears&&read().units[0].withdraw_wounded,'missing cavalry tactics');
        fields({kind:'mangonel',aim_clusters:true},'kind aim_clusters');
        const siegeUnit=read().units[0];
        check(siegeUnit.aim_clusters&&!siegeUnit.flank_spears&&!siegeUnit.withdraw_wounded,'incompatible tactics after replacing cavalry');
        fields({kind:'archer',kite:true},'kind kite');
        check(read().units[0].kite&&!read().units[0].aim_clusters,'archer firing behavior');
        click('Brief and camera');
        fields({lethal:false},'lethal');
        check(!read().units[0].kite&&!read().windup,'practice retained live combat options');
        click('Undo');
        check(read().units[0].kite&&read().windup,'undo lost live combat options');
        const miners=docs.find(d=>d.goals[0].rule==='shelter');
        const index=miners.goals[0].guide.find(s=>s.until==='order').subject;
        open(miners);
        unit(index);
        click('Remove');
        check(get('[role=alert]').textContent.includes('guidance') && read().units.length===miners.units.length,'removed a guided placement');
        click('Move placement up');
        const moved=read();
        check(moved.goals[0].guide.filter(s=>s.subject===index-1).length===2,'lost select or order trigger');
        click('Undo');
        check(read().goals[0].guide[0].subject===index,'undo did not restore step');
        click('Redo');
        check(read().goals[0].guide[0].subject===index-1,'redo did not restore step');
        unit(index);
        click('Remove');
        check(read().units.length===miners.units.length-1,'could not delete unreferenced placement');

        const queue=docs.find(d=>d.goals[0].rule==='queue'&&d.goals[0].precise);
        open(queue);
        unit(queue.goals[0].subject);
        click('Remove');
        check(read().units.length===queue.units.length,'silently replaced the idle Town Center');
        click('Move placement up');
        check(read().goals[0].subject===queue.goals[0].subject-1,'lost idle Town Center');

        const grouped=docs.find(d=>d.goals.length===2 && d.goals.every(g=>g.source!=null));
        open(grouped);
        unit(grouped.goals[0].source);
        click('Remove');
        check(read().units.length===grouped.units.length,'removed the required attacker');
        click('Move placement down');
        check(read().goals[0].source===1 && read().goals[1].source===0,'swapped the required shooters');
        unit(grouped.goals[0].protect);
        click('Move placement up');
        check(read().goals.every(g=>g.protect===1),'lost the protected squad');
        click('Remove');
        check(read().units.length===grouped.units.length,'removed a protected unit');

        const camera=docs.find(d=>d.goals[0].rule==='camera');
        open(camera);
        click('View 1');
        fields({x:1110},'x');
        check(read().goals[0].x===1110,'bookmark did not update goal');
        objective(0);
        fields({y:1290},'y');
        check(read().bookmarks[0].y===1290,'goal did not update bookmark');
        step({text:'Recall [apply_camera_location_1]',until:'command',command:'apply_camera_location_1'});
        fields({slot:2},'slot');
        const other=read().goals[0];
        check(other.x===camera.bookmarks[1].x&&other.y===camera.bookmarks[1].y,'wrong camera destination');
        check(other.hint.includes('[apply_camera_location_2]')&&other.guide[0].command==='apply_camera_location_2','stale recall key');
        click('Duplicate');
        const copy=read().goals.at(-1);
        check(copy.slot!==other.slot && copy.guide[0].command==='apply_camera_location_'+copy.slot,'duplicated camera slot');
        click('Move objective up');
        check(read().goals[2].after===0,'lost trigger after reorder');
        click('Move objective up');
        check(read().goals[2].after===1,'trigger did not follow its parent');
        objective(1);
        check(get('[aria-label="Move objective down"]').disabled,'allowed a backwards dependency');
        click('Remove');
        check(read().goals.length===3,'allowed deletion of a parent');
        click('+ Add view');
        const map=get('canvas'),box=map.getBoundingClientRect();
        map.dispatchEvent(new PointerEvent('pointerdown',{clientX:box.left+box.width/2,clientY:box.top+box.height/2}));
        const placed=read().bookmarks.at(-1);
        check(Math.abs(placed.x-2100)<8&&Math.abs(placed.y-2100)<8,'saved view did not follow the map click');
    },designs);
    console.log('Placement references, guided steps, objective order, dependent triggers and linked camera views passed.');
    // Draw a river with a real pointer capture. Undo and redo must restore
    // both the map and the editable rectangle, including reverse drags.
    await page.evaluate(()=>{
        const {open,fields,click}=driver;
        open();fields({terrain:'mixed'},'terrain');click('+ Add water');
    });
    const box=await page.locator('#scenario-editor canvas').boundingBox();
    await page.mouse.move(box.x+box.width*.65,box.y+box.height*.62);
    await page.mouse.down();
    await page.mouse.move(box.x+box.width*.4,box.y+box.height*.35,{steps:7});
    await page.mouse.up();
    const [river,before,after]=await page.evaluate(()=>{
        const {click,read}=driver;
        const area=()=>read().water[0];
        const r=area();click('Undo');const b=area();click('Redo');return [r,b,area()];
    });
    assert(river.w>600 && river.h>500 && river.h<4200);
    assert.deepEqual(before,{x:1800,y:0,w:600,h:4200});
    assert.deepEqual(after,river);
    console.log('Water drawing, undo, redo, source and protected placement references passed.');
    assert.deepEqual(errors,[]);
}
(async()=>{
    const browser=await chromium.launch({executablePath:process.env.CHROME});
    try{await test(browser)}finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
