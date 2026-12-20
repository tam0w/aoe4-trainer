// Test the real Web export in a fresh browser context. All commands use the UI.
const { chromium } = require('playwright-core');
const { strict: assert } = require('node:assert');
const { existsSync } = require('node:fs');
const url = process.env.TRAINER_URL || 'http://127.0.0.1:8060/';

async function sample() {
    const gl = document.getElementById('canvas').getContext('webgl2');
    const clear = gl.clear;
    const times = [];
    // Count actual WebGL clears as well as browser animation callbacks.
    // This renderer clears its main viewport once per active frame.
    let clears = 0;
    gl.clear = function(...args) {
        clears++;
        return clear.apply(this, args);
    };
    try {
        await new Promise(resolve => {
            function frame() {
                times.push(performance.now());
                if (times.at(-1) - times[0] < 6000) requestAnimationFrame(frame);
                else resolve();
            }
            requestAnimationFrame(frame);
        });
    } finally {
        gl.clear = clear;
    }
    const elapsed = times.at(-1) - times[0];
    const dt = times.slice(1).map((t, i) => t - times[i]).sort((a,b) => a-b);
    return {
        fps: +(1000 * dt.length / elapsed).toFixed(1),
        p95ms: +dt[Math.ceil(dt.length * .95) - 1].toFixed(1),
        worstMs: +dt.at(-1).toFixed(1), over50ms: dt.filter(ms => ms > 50).length,
        frames: dt.length, clears
    };
}

// Read a copy of Godot's persisted data. Never seed the store or edit run results.
function readSave() {
    return new Promise((resolve, reject) => {
        const req = indexedDB.open('/userfs');
        req.onerror = () => reject(req.error);
        req.onsuccess = () => {
            const db = req.result;
            const read = db.transaction('FILE_DATA').objectStore('FILE_DATA')
                .get('/userfs/godot/app_userdata/tam0w’s AoE4 practice/practice.json');
            read.onsuccess = () => {
                try {
                    resolve(read.result && JSON.parse(new TextDecoder().decode(read.result.contents)));
                } catch (error) { reject(error); }
            };
            read.onerror = () => reject(read.error);
            db.close();
        };
    });
}

// Deliberately stall the engine. Setup must remain usable and hand the choices to Godot.
async function startup(browser) {
    for (const auto of [false,true]) {
        const width = auto ? 1280 : 2560, height = auto ? 800 : 1440;
        const page = await browser.newPage({ viewport:{width,height}, deviceScaleFactor:auto?2:1 });
        const wait = ms => page.waitForTimeout(ms);
        const errors=[], requests=[];
        page.on('pageerror',error=>{errors.push(error.message);console.error(error.message);});
        page.on('console',message=>{
            if(message.type()==='error'||message.text().includes('SCRIPT ERROR')) {
                errors.push(message.text());
                console.error(message.text());
            }
        });
        page.on('request', r => requests.push(r));
        let release;
        const pending = new Promise(resolve=>{ release=resolve; });
        if (auto) await page.addInitScript(() => {
            Object.defineProperty(window, 'caches', { get() { throw new Error('Storage denied'); } });
        });
        await page.route('**/index.wasm*', async route=>{await pending; await route.continue();});
        const start = Date.now();
        await page.goto(url,{waitUntil:'commit'});
        const snap = async name=>{
            if(process.env.WEB_SHOTS) {
                await page.mouse.move(4,4);
                await wait(300);
                await page.screenshot({path:process.env.WEB_SHOTS+'/'+name+'.png'});
            }
        };
        await page.locator('#continue').waitFor({state:'visible'});
        await page.locator('#drill option').first().waitFor({state:'attached'});
        console.log('Setup ready (ms)',Date.now()-start);
        const choices = await page.locator('#drill option').evaluateAll(rows => rows.map(row => row.value));
        const scenarios = require('node:fs').readdirSync('scenarios')
            .filter(name => /^\d+\.json$/.test(name)).map(name => 'live-' + name.slice(0,-5));
        const guided = Array.from({length:8}, (_,i) => 'guided-' + i);
        assert.deepEqual(choices.sort(), ['', ...scenarios, ...guided].sort());
        const profile = '.tools/Titus.rkp';
        if (auto) {
            await page.locator('#drill').selectOption('guided-2');
            await page.locator('#exclusive').click();
            if (existsSync(profile)) await page.locator('#rkp').setInputFiles(profile);
            await snap('queued');
        } else {
            await snap('setup');
            await page.locator('#rkp').setInputFiles({name:'invalid.rkp',mimeType:'text/plain',buffer:Buffer.from('{}')});
        }
        await page.locator('#continue').click();
        release();
        if (!auto) {
            await page.locator('#error').waitFor({timeout:45000});
            await page.locator('#remove').click();
            await page.locator('#continue').click();
        }
        const loaded = async () => {
            await page.waitForSelector('#status',{state:'detached',timeout:45000});
            await page.waitForSelector('#game-profile',{state:'attached'});
            await wait(950);
        };
        await loaded();
        for (const file of ['index.wasm','index.pck']) {
            assert.equal(requests.filter(r=>r.url().endsWith('/'+file)).length,1,file+' should load once');
        }
        assert(requests.every(r=>r.method()==='GET' && r.url().startsWith(url)), 'setup makes only local asset requests');
        const canvas = await page.locator('canvas').evaluate(c=>[c.width,c.clientWidth,devicePixelRatio]);
        console.log('Canvas backing, CSS width, DPR',canvas);
        assert.equal(canvas[0],canvas[1]*canvas[2]);
        await snap(auto?'started':'menu');
        const click = async (x,y)=>{
            await page.mouse.click(width/2+(x-720)*height/900,y*height/900);
            await wait(220);
        };
        if (!auto) {
            await click(784,40);
            await snap('controls');
            await click(1045,244);
            await snap('editing');
            await click(783,244);
            await click(783,244);
            await page.keyboard.press('Control+Shift+j');
            await wait(800);
            assert.deepEqual((await page.evaluate(readSave)).keys.select_focus_capital,['Ctrl+Shift+J']);
            await click(1018,148);
            await page.keyboard.press('Control+Shift+j');
            await snap('lookup');
            await click(903,148);
            await click(120,803);
            await snap('reset');
            await page.keyboard.press('Enter');
            await wait(600);
            assert.deepEqual((await page.evaluate(readSave)).keys.select_focus_capital,['Ctrl+H']);
            await click(120,240);
            await snap('groups');
            await click(120,156);
            await click(912,40);
            await snap('settings');
            const configPicker = page.waitForEvent('filechooser',{timeout:8000});
            await wait(150);
            await click(140,130);
            const config = 'configuration = { [13]={setting="mousebuttonpanspeedfactor",variantFloat=-1.25000,}, [22]={setting="distanceratewheelfactor",variantFloat=1.50000,}, } version = 100';
            await (await configPicker).setFiles({name:'configuration_system.lua', mimeType:'text/plain', buffer:Buffer.from(config)});
            await wait(600);
            await snap('settings-import');
            assert.equal((await page.evaluate(readSave)).settings.drag_speed,100);
            await click(886,558);
            await wait(700);
            const importedSettings=(await page.evaluate(readSave)).settings;
            assert.equal(importedSettings.drag_speed,125);
            assert.equal(importedSettings.drag_reverse,true);
            assert.equal(importedSettings.zoom_speed,18);
            assert.equal(importedSettings.edge_width,128);
            await click(459,547); // 85%
            await wait(600);
            assert.equal((await page.evaluate(readSave)).settings.ui_scale,85);
            await click(784,40);
            await snap('controls-85');
            if (existsSync(profile)) {
                const chooser = page.waitForEvent('filechooser',{timeout:8000});
                await wait(150); // Let Chromium enable file chooser interception before clicking.
                await click(1360,137);
                await (await chooser).setFiles(profile);
                await wait(1200);
                assert.equal((await page.evaluate(readSave)).name,'Titus');
                await snap('imported');
            }
            // Playwright routing disables HTTP caching. This proves the large
            // files are reusable even when a browser has dropped the HTTP entry.
            const before = requests.length;
            const reloading = Date.now();
            await page.reload();
            await loaded();
            const assets = requests.slice(before).filter(r=>/index\.(pck|wasm)$/.test(r.url()));
            assert.deepEqual(assets.map(r=>r.url()),[]);
            console.log('Reload (including 950 ms settle)',Date.now()-reloading,'ms, no engine or pack transfer');
            const saved = await page.evaluate(readSave);
            assert.equal(saved.settings.ui_scale,85);
            assert.equal(saved.settings.drag_speed,125);
            if (existsSync(profile)) assert.equal(saved.name,'Titus');
            // A game update must be able to reuse the engine independently.
            await page.evaluate(async () => {
                const cache = await caches.open('aoe4-practice-assets-v1');
                for (const req of await cache.keys()) {
                    if (new URL(req.url).pathname.endsWith('index.pck')) await cache.delete(req);
                }
            });
            const update = requests.length;
            await page.reload();
            await loaded();
            const changed = requests.slice(update).filter(r=>/index\.(pck|wasm)$/.test(r.url()));
            assert.deepEqual(changed.map(r=>r.url()),[url+'index.pck']);
        } else {
            const saved = await page.evaluate(readSave);
            assert.equal(saved.settings.exclusive,true);
            if (existsSync(profile)) assert.equal(saved.name,'Titus');
        }
        assert.deepEqual(errors,[]);
        await page.close();
    }
    console.log('Startup checks passed');
}

// Use real browser directory handles in temporary origin storage. Only the
// user-operated OS picker is substituted. Nothing reads a player's actual files.
async function fileDiscovery(browser) {
    const page = await browser.newPage({viewport:{width:1440,height:900}});
    const errors = [], requests = [];
    page.on('pageerror',e=>errors.push(e.message));
    page.on('console',m=>{ if(m.type()==='error'||m.text().includes('SCRIPT ERROR')) errors.push(m.text()); });
    page.on('request',r=>requests.push(r));
    const wait = ms=>page.waitForTimeout(ms);
    const click = async(x,y)=>{await page.mouse.click(x,y);await wait(300)};
    const snap = async name=>{
        if(process.env.WEB_SHOTS) await page.screenshot({path:process.env.WEB_SHOTS+'/'+name+'.png'});
    };
    const choose = id=>page.locator('#'+id).click({timeout:6000});
    const loaded = async()=>{
        await page.waitForSelector('#status',{state:'detached',timeout:60000});
        await wait(1300);
    };
    await page.goto(url,{waitUntil:'commit'});
    await page.locator('#drop').waitFor();
    await page.locator('#drill option').first().waitFor({state:'attached'});
    assert.equal(await page.locator('.file-pick:visible').count(),0);
    assert.equal(await page.locator('#file-status').textContent(),'No files selected');
    const profile = name=>'profile = { name = "'+name+'", bindingGroups = { camera = {{command="pan",keycombos={{combo="MouseMiddle"}}}}, }, }';
    const config='configuration = {[64]={setting="mousebuttonpanspeedfactor",variantFloat=-1.30000,},}';
    await page.evaluate(async ({profile,alt,config})=>{
        const dir=await navigator.storage.getDirectory();
        async function write(path,text){
            const parts=path.split('/'), name=parts.pop();
            let d=dir;
            for(const key of parts) d=await d.getDirectoryHandle(key,{create:true});
            const f=await d.getFileHandle(name,{create:true}), w=await f.createWritable();
            await w.write(text); await w.close();
        }
        const base='My Games/Age of Empires IV/';
        await write(base+'keyBindingProfiles/A.rkp',profile);
        await write(base+'keyBindingProfiles/B.rkp',alt);
        await write(base+'configuration_system.lua',config);
        await write(base+'Users/42/configuration_user.lua','configuration={}');
        await write('Unrelated/private.rkp','ignore');
        await write('steamapps/compatdata/1466860/pfx/drive_c/users/steamuser/Documents/'+base+'configuration_system.lua',config);
        const library=await dir.getDirectoryHandle('steamapps');
        const found=await gameFiles.scan(library);
        if(found.length!==1||found[0].kind!=='system') throw new Error('Proton path');
        await dir.removeEntry('steamapps',{recursive:true});
        window.showDirectoryPicker = async opts=>{
            if(opts.mode!=='read'||opts.startIn!=='documents') throw new Error('Picker options');
            return dir;
        };
    },{profile:profile('First'),alt:profile('Second'),config});
    await choose('drop');
    await page.locator('#profile-choice').waitFor({timeout:8000});
    assert.equal(await page.locator('#profile-choice option').count(),4);
    assert.equal(await page.locator('#file-status').textContent(),'Found 2 hotkey profiles and 2 settings files.');
    assert(await page.locator('#continue').isDisabled());
    await snap('choose-profile');
    assert.equal(await page.locator('#profile-choice').inputValue(),'');
    assert.equal(await page.locator('#config-choice option:checked').textContent(),'configuration_system.lua');
    await page.locator('#profile-choice').selectOption({label:'B.rkp'});
    assert.equal(await page.locator('#continue').textContent(),'Review settings');
    await snap('files');
    await choose('continue');
    await page.locator('#changes').waitFor({timeout:60000});
    assert((await page.locator('#changes').innerText()).includes('130%'));
    await snap('review');
    await choose('continue');
    await loaded();
    const saved=await page.evaluate(readSave);
    assert.equal(saved.name,'Second');
    assert.equal(saved.settings.drag_speed,130);
    assert.equal(saved.settings.drag_reverse,true);
    await click(912,40);
    await click(427,132);
    await page.locator('#drop').waitFor({timeout:6000});
    assert.equal(await page.locator('.file-pick:visible').count(),0);
    assert.equal(await page.locator('#continue').textContent(),'Continue with current hotkeys');
    assert(await page.locator('#setup-load').isHidden());
    await page.evaluate(()=>{window.showDirectoryPicker=async()=>(await navigator.storage.getDirectory()).getDirectoryHandle('empty',{create:true})});
    await choose('drop');
    await page.locator('#error').waitFor({timeout:5000});
    assert.equal(await page.locator('#file-status').textContent(),'No AoE IV files found in this folder.');
    await snap('empty-folder');
    await page.evaluate(()=>{window.showDirectoryPicker=async()=>{throw new DOMException('Denied','NotAllowedError')}});
    await choose('drop');
    await page.locator('#error').waitFor({timeout:5000});
    assert.equal(await page.locator('#file-status').textContent(),'Couldn’t check this folder.');
    await page.locator('#rkp').setInputFiles({name:'manual.rkp',mimeType:'text/plain',buffer:Buffer.from(profile('Manual'))});
    await choose('continue');
    await loaded();
    const manual=await page.evaluate(readSave);
    assert.equal(manual.name,'Manual');
    assert.equal(manual.settings.drag_speed,130);
    // Chromium also exposes local blob: reads to Playwright.
    assert(requests.every(r=>r.method()==='GET' && (r.url().startsWith(url) ||
        r.url().startsWith('blob:'+new URL(url).origin+'/'))));
    // Exercise the folder input fallback without operating the OS dialog.
    const fs = require('node:fs'), path = require('node:path');
    const temporary=fs.mkdtempSync(path.join(require('node:os').tmpdir(),'aoe4-fixture-'));
    try {
        const keys=path.join(temporary,'My Games','Age of Empires IV','keyBindingProfiles');
        fs.mkdirSync(keys,{recursive:true});
        fs.writeFileSync(path.join(keys,'Portable.rkp'),profile('Portable'));
        await click(427,132);
        await page.locator('#drop').waitFor({timeout:6000});
        await page.evaluate(()=>{window.showDirectoryPicker=undefined;});
        const picker=page.waitForEvent('filechooser',{timeout:8000});
        await wait(150);
        await choose('drop');
        await (await picker).setFiles(temporary);
        await page.locator('#profile-choice').waitFor({timeout:5000});
        assert.equal(await page.locator('#profile-choice option:checked').textContent(),'Portable.rkp');
        assert.equal(await page.locator('#file-status').textContent(),'Found 1 hotkey profile. No settings file found.');
        assert.equal(await page.locator('#continue').textContent(),'Import hotkeys and continue');
        await snap('hotkeys-only');
        await choose('continue');
        await loaded();
        assert.equal((await page.evaluate(readSave)).name,'Portable');
    } finally {
        fs.rmSync(temporary,{recursive:true,force:true});
    }
    assert.deepEqual(errors,[]);
    await page.close();
    console.log('Folder discovery, multiple profiles, settings review, reopen, denial and manual import passed');
}

async function run(browser) {
    if (process.argv.includes('--files')) return fileDiscovery(browser);
    if (process.argv.includes('--startup')) return startup(browser);
    const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', m => {
        if (m.type() === 'error' || m.text().includes('SCRIPT ERROR')) errors.push(m.text());
    });
    const wait = ms => page.waitForTimeout(ms);
    const saveWhen = async (label, matches, timeout = 6000) => {
        const until = Date.now() + timeout;
        do {
            assert.deepEqual(errors, []);
            const saved = await page.evaluate(readSave);
            if (saved && matches(saved)) return saved;
            await wait(350);
        } while (Date.now() < until);
        throw new Error('Timed out waiting for browser storage: ' + label);
    };
    // Coordinates refer to the 1440×900 Godot canvas, displayed at 1280×800.
    const click = async (x, y, button = 'left') => {
        await page.mouse.click(x / 1.125, y / 1.125, { button });
        await wait(170);
    };
    const selectBox = async (left, top, right, bottom) => {
        await page.mouse.move(left / 1.125, top / 1.125);
        await page.mouse.down();
        await page.mouse.move(right / 1.125, bottom / 1.125, { steps: 6 });
        await page.mouse.up();
    };
    const keys = async (...chords) => {
        for (const chord of chords) {
            await page.keyboard.press(chord);
            await wait(95);
        }
    };
    const snap = async name => {
        if (process.env.WEB_SHOTS) await page.screenshot({ path: process.env.WEB_SHOTS + '/' + name + '.png' });
    };
    const start = Date.now();
    await page.goto(url);
    await page.locator('#continue').click();
    await page.waitForSelector('#status', { state: 'detached', timeout: 90000 });
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))));
    console.log('Load to menu (ms)', Date.now() - start);
    console.log('WebGL', await page.evaluate(() => {
        const gl = document.getElementById('canvas').getContext('webgl2');
        return gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL);
    }));
    if (process.argv.includes('--coach')) {
        await keys('Home',...Array(5).fill('ArrowDown'));
        await click(679,802);
        await snap('menu');
        await click(690,532);await wait(850);await snap('read');
        await keys('Control+Comma');await snap('guards');
        await click(780,165,'right');await wait(1410);await snap('clear');
        await selectBox(604,360,989,555);await snap('picked');
        await keys('f');await click(470,400);
        await snap('in');
        const run=(await saveWhen('guided success',d=>d.runs?.length===1,12000)).runs[0];
        assert.equal(run.drill,22);
        assert.equal(run.mistakes,0);
        assert.equal(run.hints,true);
        assert.deepEqual(errors,[]);
        console.log('Guided garrison passed',run.seconds);
        return;
    }
    if (process.argv.includes('--fleet')) {
        await wait(300);
        await keys('Home',...Array(15).fill('ArrowDown'));
        await click(968,121);
        const form=page.locator('#scenario-editor');
        await form.waitFor({timeout:5000});
        const press=label=>form.getByRole('button',{name:label,exact:true}).click({timeout:5000});
        assert.equal(await form.locator('header input').inputValue(),'Grouping warships');
        await press('Test set');
        await form.waitFor({state:'detached',timeout:5500});
        for(let i=0;i<2;i++){
            await wait(i?1900:650);await snap('fleet'+i);
            await keys('Control+Shift+d','Control+1');await wait(240);
            await keys('2');await snap('dock'+i);
            await keys('a');await wait(230);await keys('1');await click(1150,451,'right');
        }
        await form.waitFor({timeout:5500});
        assert.equal(await form.locator('[role=alert]').textContent(),'2 of 2 attempts clean.');
        await press('‹ Scenarios');await wait(300);
        await keys('Home',...Array(5).fill('ArrowDown'));
        await click(968,121);
        await form.getByRole('button',{name:/Shelter the miners/}).click({timeout:4000});
        await form.locator('button.step-title').last().click();
        const instruction=form.locator('[name=instruction]');
        await instruction.scrollIntoViewIfNeeded();
        assert.match(await instruction.inputValue(),/\[Seek shelter\]/);
        await snap('guide');
        const insert=form.locator('.guide .insert-key');
        await instruction.fill('Press ');
        await insert.selectOption('villager_seek_shelter');
        assert.equal(await instruction.inputValue(),'Press [Seek shelter]');
        const download=page.waitForEvent('download',{timeout:4000});
        await press('Export file');
        const saved=JSON.parse(require('node:fs').readFileSync(await (await download).path()));
        assert.equal(saved.goals[0].guide.at(-1).text,'Press [villager_seek_shelter]');
        assert.deepEqual(errors,[]);
        console.log('Fleet 2/2, readable guidance and player-specific hotkeys passed');
        return;
    }
    if (process.argv.includes('--field')) {
        // Play exported library entries using the same Test and inputs as an author.
        const form=page.locator('#scenario-editor');
        const press=label=>form.getByRole('button',{name:label,exact:true}).click({timeout:5500});
        const right=(x,y)=>click(x,y,'right');
        const show=()=>form.waitFor({timeout:6500});
        const startTest=async()=>{
            await press('Test');
            await form.waitFor({state:'detached',timeout:5500});
            await wait(650);
        };
        const run=async(name,label,play)=>{
            await click(968,121);
            await show();
            assert.equal(await form.locator('header input').inputValue(),name);
            if(label==='river')await snap('water-editor');
            await startTest();
            await snap(label+'-start');
            await play();
            await form.waitFor({timeout:10000});
            const message=await form.locator('[role=alert]').textContent();
            assert.match(message,/Test passed/);
            console.log(name,message);
            assert.deepEqual(errors,[]);
            await press('‹ Scenarios');
            await form.waitFor({state:'detached',timeout:5500});
            await keys('ArrowDown');
        };
        try {
            await keys('Home',...Array(16).fill('ArrowDown'));
            await run('Landing across a river','river',async()=>{
                await keys('1'); await right(720,378); await wait(2180);
                await keys('2'); await snap('river-loaded');
                await keys('f'); await click(988,329); await wait(800);
                await snap('river-crossing');
            });
            await run('Raiding a mining camp','raid',async()=>{
                // The lance lands sooner than a normal melee attack. Order
                // the retreat before waiting on a screenshot of the hit.
                await keys('1');await right(670,262);await wait(2850);
                await keys('1');await right(152,327);await snap('raid-contact');
                await wait(1250);
                await snap('raid-retreat');
                // Keep riding past the first fallback point, clear of pursuing spears.
                await right(146,318);
            });
            await run('Focusing siege behind infantry','siege',async()=>{
                await keys('1');await right(1090,349);await keys('2');await right(193,631);
                await wait(1650);await snap('siege-flank');
            });
            await run('Defending miners with an outpost','outpost',async()=>{
                await keys('1','g');await wait(1000);await keys('2');await right(1120,322);
                await wait(2450);await snap('outpost-aim');
                await wait(11100);await snap('outpost-recovery');
                await keys('Shift+g');
            });
            await run('Splitting ranged fire','fire',async()=>{
                await keys('1');await right(1130,585);await keys('2');await right(1130,268);
                await wait(2250);await snap('fire-split');
            });
            await run('Stopping a cavalry charge','brace',async()=>{
                await keys('1');await right(566,546);await wait(2020);await keys('v');
                await page.mouse.move(705,345);await wait(1610);await snap('brace-approach');
            });
            await run('Dodging a mangonel volley','dodge',async()=>{
                await keys('1');await wait(2030);await right(191,257);
                await wait(135);await snap('dodge-flight');
            });
            await run('Moving between volleys','kite',async()=>{
                await keys('1','a');await click(1190,440);await wait(325);await right(358,450);await wait(790);
                await keys('a');await click(1100,440);await wait(635);await right(258,450);await wait(790);
                await keys('a');await click(950,440);await wait(510);await snap('kite-third');
            });
            await run('Pulling a wounded knight back to a monk','heal',async()=>{
                await click(890,424);await right(272,456);await keys('1','v');await wait(1840);await snap('heal-withdraw');
            });
            await run('Switching targets between shots','switch',async()=>{
                await keys('1');await right(960,282);await wait(1330);await right(960,566);
                await wait(540);await snap('switch-second');
            });
            await run('Surrounding archers','surround',async()=>{
                await keys('1');await right(900,222);await keys('2');await right(900,671);
                await wait(1170);await snap('surround-flanks');
                await keys('1','a');await click(840,454);await keys('2','a');await click(840,454);
            });
            await run('Baiting a cavalry charge','bait',async()=>{
                await keys('2','v','1');await wait(2030);await right(405,451);await wait(720);await snap('bait-pull');
            });
            await run('Defending two camps at once','raids',async()=>{
                await keys('1','g','2','2');await right(250,416);await wait(750);await snap('raids-knight');
                await wait(3450);await keys('Shift+F1');await snap('raids-tower');await wait(6100);await keys('Shift+g');
            });
            await run('Covering reinforcements','reinforce',async()=>{
                await keys('3');await right(678,425);await keys('2');await right(1080,625);
                await keys('Shift+1');await wait(1120);await keys('3','v');await wait(1640);await snap('reinforce-intercept');
            });
        } catch(e) {
            console.error(errors.slice(0,5));
            await snap('field-problem');
            throw e;
        }
        return;
    }
    if (process.argv.includes('--catalog')) {
        const fs=require('node:fs');
        const form=page.locator('#scenario-editor');
        const press=label=>form.getByRole('button',{name:label,exact:true}).click({timeout:4000});
        const ids=[17,18,19,20,21,22,23,0,3,15,7,2,9,10,16,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,1,11,12,13,14,4,5,6];
        const titles=new Set();
        await wait(300);await keys('Home');
        for (const id of ids) {
            if (titles.size) await keys('ArrowDown');
            await click(968,121);
            await form.waitFor({timeout:4500});
            const title=await form.locator('header input').inputValue();
            assert(!titles.has(title),title);
            titles.add(title);
            const [download]=await Promise.all([
                page.waitForEvent('download',{timeout:15000}),
                press('Export file')
            ]);
            const file=await download.path();
            const design=JSON.parse(fs.readFileSync(file,'utf8'));
            assert.equal(design.title,title);
            const path='scenarios/'+id+'.json';
            assert.deepEqual(design,JSON.parse(fs.readFileSync(path,'utf8')),path);
            console.log('Editor export',id,title);
            await press('‹ Scenarios');await form.waitFor({state:'detached',timeout:4500});
        }
        assert.deepEqual(errors,[]);
        return;
    }
    if (process.argv.includes('--roster')) {
        const form=page.locator('#scenario-editor');
        const field=k=>form.locator('[name='+k+']');
        const button=label=>form.getByRole('button',{name:label,exact:true}).click({timeout:5000});
        await wait(400);
        await click(1125,121);
        await form.waitFor({timeout:5000});
        await form.locator('header input').fill('Train a crossbowman');
        await field('repeats').fill('1');
        await field('match_training').selectOption('true');
        for (const [kind,x,y] of [
            ['archery_range',900,2100], ['monastery',650,1870], ['siege_workshop',1170,1900],
            ['keep',450,2120], ['university',1330,2140], ['ram',750,2320],
            ['mangonel',940,2320], ['handcannoneer',1090,2310], ['crossbowman',630,2290]
        ]) {
            await button('+ Add placement');
            await field('kind').selectOption(kind);
            await field('x').fill(String(x));
            await field('y').fill(String(y));
        }
        await snap('crossbow-stats');
        await button('+ Add objective');
        await field('rule').selectOption('produce');
        await field('title').fill('Train one crossbowman');
        await field('key').selectOption('produce_crossbowman');
        await field('limit').fill('45');
        await button('Save scenario');
        await form.waitFor({state:'detached',timeout:5000});
        const saved=await saveWhen('custom training time',d=>d.scenarios?.[100]);
        assert.equal(saved.scenarios[100].match_training,true);
        await keys('Enter');
        await wait(700);
        await keys('Shift+v','w');
        await wait(800);await snap('roster');
        const run=(await saveWhen('crossbowman trained',d=>d.runs?.length===1,51000)).runs[0];
        assert.equal(run.mistakes,0);
        assert(run.seconds>=22.5 && run.seconds<29,JSON.stringify(run));
        assert.deepEqual(errors,[]);
        console.log('New unit and building roster, saved base timing and crossbow training passed',run.seconds);
        return;
    }
    const depositOnly=process.argv.includes('--deposit');
    if (depositOnly || process.argv.includes('--miners') || process.argv.includes('--garrison')) {
        await keys('Home',...Array(5).fill('ArrowDown'));
        await click(679,802); await snap('miners-menu'); await keys('Enter');
        await wait(400); await snap('miners');
        await keys('Control+Period');
        await keys('Control+Comma'); await click(780,165,'right');
        await wait(1530);
        await selectBox(604,360,989,555);
        if (depositOnly) {
            await click(470,400,'right');
        } else if (process.argv.includes('--garrison')) {
            await keys('f'); await click(470,400);
        } else await keys('g');
        await snap('selection');
        await wait(3500); await snap('shelter');
        const run=(await saveWhen('miners result',d=>d.runs?.length===1,10000)).runs[0];
        assert.equal(run.drill,22);
        assert.equal(run.mistakes,depositOnly?1:0);
        assert.deepEqual(errors,[]);
        console.log(depositOnly?'Town Center drop-off did not count as shelter':'Sheltering miners after clearing military passed');
        return;
    }
    if (process.argv.includes('--transfer')) {
        await keys('Home','ArrowDown','ArrowDown','ArrowDown','ArrowDown');
        await click(679,802);await snap('camera-menu');await keys('Enter');
        await wait(500);
        await keys('Shift+F1','Control+h');
        const first=(await saveWhen('initial camera run',d=>d.runs?.length===1,12000)).runs[0];
        assert.equal(first.drill,21);
        assert.equal(first.mistakes,0);
        await wait(800);await snap('baseline');
        await click(1308,397);
        await wait(400);await snap('practice');
        for(let i=0;i<5;i++){
            const seed=(first.variant+i*104729)&0x7fffffff;
            const east=i===1 || (i>1 && (seed>>(i+1))&1);
            await keys(east?'Shift+F2':'Shift+F1');
            if(i<4)await wait(1490);
        }
        const practice=(await saveWhen('repeat isolated camera switch',d=>d.runs?.length===2,8000)).runs[0];
        assert.equal(practice.clean,5);
        assert.equal(practice.baseline.index,0);
        await wait(900);await snap('set-results');
        await click(1340,429);await wait(320);await snap('second-attempt');
        await click(130,121);await wait(310);await snap('back-to-attempts');
        await click(1260,286);await wait(520);await snap('retest');
        await keys('Shift+F2','Control+h');
        const final=(await saveWhen('camera retest',d=>d.runs?.length===3,10000)).runs[0];
        assert(final.baseline.retest);
        assert.equal(final.hints,false);
        assert.equal(final.design.goals[0].x,3300);
        assert.equal(final.mistakes,0);
        await wait(700);await snap('comparison');
        await page.setViewportSize({width:2560,height:1440});await wait(500);await snap('comparison-1440p');
        await page.setViewportSize({width:1280,height:800});await wait(350);
        // Reopen the second attempt from History. It was on the other side.
        await click(656,40);await click(190,262);await wait(820);
        await click(1340,429);await wait(300);await snap('review-east');
        await click(1308,397);await wait(460);await snap('repeat-east');
        const repeatedSeed=(practice.variant+104729)&0x7fffffff;
        for(let i=0;i<5;i++){
            const seed=(repeatedSeed+i*104729)&0x7fffffff;
            const flipped=i===1 || (i>1 && (seed>>(i+1))&1);
            await keys(flipped?'Shift+F1':'Shift+F2');
            if(i<4)await wait(1490);
        }
        const selected=(await saveWhen('repeat a reviewed attempt',d=>d.runs?.length===4,13000)).runs[0];
        assert.equal(selected.variant,repeatedSeed);
        assert.equal(selected.design.goals[0].x,3300);
        assert.equal(selected.clean,5);
        assert.deepEqual(errors,[]);
        console.log('Baseline, five isolated attempts, alternate full scenario, comparison and five repeats from History passed');
        return;
    }
    if (process.argv.includes('--editor')) {
        const fs = require('node:fs');
        const form = page.locator('#scenario-editor');
        const name = form.locator('header input');
        const press = async label => form.getByRole('button',{name:label,exact:true}).click({timeout:4000});
        const shown = () => form.waitFor({timeout:4500});
        const closed = () => form.waitFor({state:'detached',timeout:5500});
        const edit = async () => {await click(968,121);await shown()};
        const message = text=>form.locator('[role=alert]').filter({hasText:text}).waitFor({timeout:5500});
        const test = async()=>{
            await press('Test');await closed();await wait(480);
            await keys('F4','Shift+q');
            await shown();await message('Test passed');
        };
        try {
            await wait(300);
            await snap('library');
            // Every entry opens as a complete, independent editable definition.
            await keys('Home');
            const titles=new Set();
            for(let i=0;i<38;i++){
                if(i) await keys('ArrowDown');
                await edit();
                titles.add(await name.inputValue());
                assert((await form.locator('nav button:not(.new)').count())>=3);
                if(i===7){
                    await snap('sites-editor');
                    await form.locator('nav button').filter({hasText:'Enemy'}).first().click();
                    await snap('raid-editor');
                    await page.setViewportSize({width:2560,height:1440});await wait(350);
                    await snap('raid-editor-1440p');
                    await page.setViewportSize({width:1280,height:800});await wait(300);
                    await form.locator('nav button').filter({hasText:'Stop the counterattack'}).click();
                    await press('Isolate this objective');await message('One objective');
                    assert.equal(await form.locator('[name=repeats]').inputValue(),'5');
                    await snap('isolated');
                    await press('Test');await closed();await wait(900);await snap('intercept');
                    await click(31,29);await shown();await press('Undo');
                    assert.equal(await name.inputValue(),'Switching between Sacred Sites');
                }
                await press('Test');await closed();await wait(440);await click(31,29);await shown();
                await press('‹ Scenarios');await closed();await wait(90);
            }
            assert.equal(titles.size,38);
            console.log('All 38 scenarios opened and launched from the editor');
            await click(1125,121);await shown();
            await name.fill('Villagers × 3');
            await form.locator('[name=repeats]').fill('3');
            await press('+ Add placement');
            await form.locator('[name=kind]').selectOption('town_center');
            const map=form.locator('canvas');
            await press('Place on map');
            await map.click({position:{x:220,y:235}});
            await press('+ Add objective');
            await form.locator('[name=rule]').selectOption('queue');
            await form.locator('[name=title]').fill('Queue five villagers');
            await form.locator('[name=count]').fill('5');
            await form.locator('[name=limit]').fill('8');
            await snap('custom-editor');
            await test();
            assert.equal((await page.evaluate(readSave)).runs.length,0);
            const [download]=await Promise.all([
                page.waitForEvent('download',{timeout:15000}),
                press('Export file')
            ]);
            const file=await download.path();
            const design=JSON.parse(fs.readFileSync(file,'utf8'));
            assert.equal(design.units[0].kind,'town_center');
            assert.equal(design.goals[0].count,5);
            assert.equal(design.repeats,3);
            await page.context().grantPermissions(['clipboard-read','clipboard-write']);
            await press('Copy link');await message('Link copied');
            const shared=await page.evaluate(()=>navigator.clipboard.readText());
            assert(shared.includes('#scenario='));
            await press('Save scenario');await closed();
            let stored=await saveWhen('editor saves',d=>d.scenarios?.[100]);
            assert.deepEqual(stored.scenarios[100],design);
            await snap('custom-library');
            await keys('Enter');await wait(520);
            for(let i=0;i<3;i++){
                await keys('F4','Shift+q');
                if(i!==2){await wait(1400);await snap('attempt-'+(i+2))}
            }
            stored=await saveWhen('automatic attempts',d=>d.runs?.length===1,12500);
            assert.equal(stored.runs[0].clean,3,JSON.stringify(stored.runs[0]));
            assert(stored.runs[0].attempts.every(a=>a.selection>=0&&a.order>=a.selection&&a.elapsed>=a.order));
            await snap('results');
            await wait(880);await keys('Escape');await edit();
            await name.fill('Edited scenario');await press('Save changes');await closed();
            await saveWhen('save changes',d=>d.scenarios?.[100]?.title==='Edited scenario');
            await page.reload();await page.waitForSelector('#status',{state:'detached',timeout:90000});await wait(550);
            await keys('Home');await edit();assert.equal(await name.inputValue(),'Edited scenario');
            await form.locator('input[type=file]').setInputFiles({name:'invalid.json',mimeType:'application/json',buffer:Buffer.from('{}')});
            await message('version 1');
            assert.equal(await name.inputValue(),'Edited scenario');
            await form.locator('input[type=file]').setInputFiles({name:'custom.json',mimeType:'application/json',buffer:Buffer.from(JSON.stringify(design))});
            await wait(270);assert.equal(await name.inputValue(),design.title);
            await press('Save scenario');await closed();await saveWhen('import',d=>d.scenarios?.[101]);
            await edit();page.once('dialog',d=>d.accept());await press('Delete scenario');await closed();
            await saveWhen('delete',d=>!d.scenarios[101]&&d.scenarios[100]);
            await page.goto('about:blank');await page.goto(shared);await shown();
            assert.equal(await name.inputValue(),design.title);
            await test();
            await press('‹ Scenarios');await closed();
            const restored=await page.evaluate(readSave);
            assert.equal(restored.runs.length,1);
            assert.deepEqual(restored.runs[0].design,design);
            assert.equal(restored.scenarios[100].title,'Edited scenario');
            assert.deepEqual(errors,[]);
            console.log('Create, test, save, repeat, history, edit, reload, import, delete and shared URL passed');
        } catch(e) {
            console.error(errors,await form.locator('[role=alert]').allTextContents());await snap('editor-failure');throw e;
        }
        return;
    }
    if (process.argv.includes('--menus')) {
        await page.setViewportSize({width:2560,height:1440});
        await wait(450);
        const point = (x,y)=>[1280+(x-720)*1.6,y*1.6];
        const tap = async(x,y)=>{await page.mouse.click(...point(x,y));await wait(240)};
        const capture = async name=>{
            await page.mouse.move(12,12);
            await wait(180);
            await snap(name);
        };
        await page.mouse.move(...point(1429,40));
        await wait(1200);
        await snap('fullscreen-hint');
        await tap(912,40);
        let current=90;
        await saveWhen('new profile at 90%',d=>d.settings.ui_scale===90);
        await capture('default-90');
        for(const percent of [90,95,85,80,100]) {
            const px = n=>Math.round(n*current/100);
            const centerY = px(80)-80+108+px(92)+Math.min(41,18+px(25))*7.5+px(62);
            const centerX = 662-(4.5-(percent-80)/5)*(px(58)+6);
            await tap(centerX,centerY);
            await saveWhen('text size '+percent,d=>d.settings.ui_scale===percent);
            current=percent;
            await capture('settings-'+percent);
            // Measure the gold active tab rule in the actual WebGL output.
            const png=await page.screenshot({clip:{x:1600,y:0,width:16,height:155}});
            const end=await page.evaluate(async data=>{
                const bitmap=await createImageBitmap(new Blob([Uint8Array.from(atob(data),c=>c.charCodeAt(0))]));
                const ctx=new OffscreenCanvas(bitmap.width,bitmap.height).getContext('2d');
                ctx.drawImage(bitmap,0,0);
                const pixels=ctx.getImageData(0,0,bitmap.width,bitmap.height).data;
                for(let i=pixels.length-4;i>=0;i-=4) {
                    if(pixels[i]>210 && pixels[i+1]>150 && pixels[i+2]<150) return Math.floor(i/(4*bitmap.width))+1;
                }
                return -1;
            },png.toString('base64'));
            assert(Math.abs(end-px(80)*1.6)<2,'Header bottom '+end+' at '+percent);
            console.log(percent+'%  header '+end+' px at 2560×1440');
            await tap(720-1.5*(px(128)+14),px(40));
            await capture('practice-'+percent);
            await tap(720+0.5*(px(128)+14),px(40));
            await capture('controls-'+percent);
            await keys('PageDown');
            await capture('controls-next-'+percent);
            await keys('PageUp');
            await tap(720+1.5*(px(128)+14),px(40));
        }
        await tap(530,222);
        await saveWhen('character layout',d=>!d.settings.physical);
        await tap(1428,265);
        await saveWhen('edge scrolling',d=>!d.settings.edge);
        await tap(640,465);
        await saveWhen('disable right-click garrison',d=>!d.settings.right_click_garrison);
        await tap(640,693);
        await saveWhen('production queue',d=>!d.settings.global_queue);
        await tap(1370,130);
        await saveWhen('restore defaults',d=>d.settings.ui_scale===90 && d.settings.global_queue && d.settings.edge && d.settings.physical);
        assert.deepEqual(errors,[]);
        console.log('Menu scaling and settings controls passed');
        return;
    }
    // Record the real API outcome. DevTools key events alone do not prove OS capture.
    await page.evaluate(() => {
        const kb = navigator.keyboard;
        if (!kb?.lock) return;
        const lock = kb.lock.bind(kb);
        kb.lock = async (...args) => {
            await lock(...args);
            window.lockGranted = true;
        };
    });
    await snap('windowed');
    await click(1347, 40);
    await page.waitForFunction(() => document.fullscreenElement && window.lockGranted, null, {timeout: 4500});
    await snap('practice');

    // Read just the bright lettering from a cropped screenshot to ignore motion
    // on the terrain behind the translucent HUD. Each drill needs its own title.
    const title = async () => {
        const png = await page.screenshot({ clip: { x: 48, y: 9, width: 340, height: 35 } });
        return page.evaluate(async bytes => {
            const image = await createImageBitmap(new Blob([Uint8Array.from(atob(bytes), c => c.charCodeAt(0))]));
            const ctx = new OffscreenCanvas(image.width, image.height).getContext('2d');
            ctx.drawImage(image, 0, 0);
            const rgba = ctx.getImageData(0, 0, image.width, image.height).data;
            let pixels = '';
            for (let i = 0; i < rgba.length; i += 4) {
                if (rgba[i] > 170 && rgba[i + 1] > 170 && rgba[i + 2] > 170) pixels += i + ',';
            }
            return pixels;
        }, png.toString('base64'));
    };
    const titles = new Set();
    const sections = [[0,3,15],[7,2,9,10,16,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38],[1,11,12,13,14],[4,5,6]];
    const startDrill = async (index, guided = false) => {
        const visible = guided ? sections.map(items=>items.filter(id=>id<8)) : [[17,18,19,20,21,22,23],...sections];
        const section = visible.findIndex(items => items.includes(index));
        const row = visible.flat().indexOf(index);
        assert(row >= 0, 'Drill is not in this mode');
        const position = 1 + section + row;
        // At 90% the list starts at y=166 and fits 15 rows.
        const rows=15;
        const maxOffset = Math.max(0,visible.flat().length + visible.length - rows);
        const offset = position < rows ? 0 : position < rows*2-1 ? Math.min(rows-1,maxOffset) : maxOffset;
        await keys('Home');
        if(offset) await keys('PageDown');
        if(offset>=rows) await keys('PageDown');
        await click(254, 166 + 676 / rows * (position - offset + 0.5));
        if ([10,13].includes(index)) await snap('library-' + index);
        await click(1245, 803);
        await wait(900);
        const text = await title();
        if (text.length <= 500) await snap('bad-title-' + index);
        assert(text.length > 500, 'Missing drill title for ' + index);
        return text;
    };
    const leave = async () => {
        await click(1368, 42);
        await click(720, 590);
    };
    const benchmark = async (label, pan = false) => {
        const measuring = page.evaluate(sample);
        if (pan) {
            for (const dir of ['Left', 'Right', 'Left', 'Right', 'Left', 'Right']) {
                await page.keyboard.down('Arrow' + dir);
                await wait(990);
                await page.keyboard.up('Arrow' + dir);
            }
        }
        const result = await measuring;
        console.log(label, result);
        assert(result.clears > 0 && Math.abs(result.clears - result.frames) < 5, label + ' skipped WebGL draws');
    };
    if (process.argv.includes('--cues')) {
        const move = async(x,y)=>{ await page.mouse.move(x/1.125,y/1.125); await wait(90); };
        // Canvas screenshots omit the browser's mouse pointer. Verify the
        // actual CSS cursor and decode the native cursor image for each action.
        const cursor = async (name, hotspot) => {
            const css = await page.locator('#canvas').evaluate(c=>getComputedStyle(c).cursor);
            if (!hotspot) {
                assert.equal(css,'default',name+' should use the system arrow');
                return;
            }
            const match = /^url\("([^"]+)"\) (\d+) (\d+), default$/.exec(css);
            assert(match,'Missing action cursor for '+name+': '+css);
            assert.deepEqual(match.slice(2).map(Number),hotspot,name+' hotspot');
            const size = await page.evaluate(async url=>{
                const bitmap=await createImageBitmap(await (await fetch(url)).blob());
                return [bitmap.width,bitmap.height];
            },match[1]);
            assert.deepEqual(size,[32,32],name+' image');
        };
        const menu = await title();
        const exit = async name=>{
            await move(31,29);
            await wait(800);
            await snap('leave-'+name);
            await click(31,29);
            await move(720,80);
            await wait(450);
            assert.equal(await title(),menu,'Exit should return directly to the menu');
            assert.equal((await page.evaluate(readSave)).runs.length,0);
        };
        await startDrill(0);
        await keys('F4','q');
        await exit('scenario');
        await keys('Tab');
        await startDrill(7,true);
        await move(472,475); await cursor('select'); await snap('select');
        await click(472,475);
        await move(884,465); await cursor('attack',[5,5]); await snap('attack');
        await click(884,465,'right');
        await move(844,325); await cursor('move'); await snap('move');
        await keys('a'); await cursor('attack-move',[16,16]); await snap('attack-move');
        await click(844,325);
        await move(784,310); await cursor('after attack-move'); await snap('order');
        await keys('d'); await cursor('patrol',[9,8]);
        await exit('guided');
        await click(1280,122);
        await wait(500);
        assert.notEqual(await title(),menu);
        await click(636,516); // First villager in free practice.
        await move(720,373); await cursor('enter Town Center',[19,18]);
        await click(720,373,'right');
        await wait(1950);
        await cursor('after entering the Town Center');
        await click(720,373);
        await move(970,430); await cursor('rally',[7,27]);
        await keys('Period','q','q'); await cursor('build',[26,15]);
        console.log('System arrow and all six native action cursors passed');
        await exit('free');
        assert.deepEqual(errors,[]);
        console.log('One-click exit from scenario, guided and free practice left history empty');
        return;
    }
    if (process.argv.includes('--picker')) {
        const preview = () => page.screenshot({ clip: { x: 501, y: 201, width: 296, height: 190 } });
        const before = await preview();
        await click(1312,234);
        await wait(300);
        await snap('shuffled');
        assert(!before.equals(await preview()), 'New setup did not change the deployment');
        await click(110,200);
        await snap('collapsed');
        await click(110,200);
        await page.mouse.move(216,335);
        await page.mouse.wheel(0,520);
        await wait(250);
        await snap('scrolled');
        await keys('PageUp');
        const firstRows = () => page.screenshot({clip:{x:96,y:153,width:306,height:114}});
        await page.mouse.move(69,240);
        const atTop = await firstRows();
        await page.mouse.down();
        await page.mouse.move(69,510,{steps:8});
        await page.mouse.up();
        await wait(180);
        assert(!atTop.equals(await firstRows()),'Dragging the left scrollbar did not change rows');
        await snap('drag-scroll');
        await keys('End');
        await snap('last');
        await keys('Home','ArrowDown','ArrowDown','ArrowDown','ArrowDown');
        await snap('knights');
        await keys('Home','Tab');
        await snap('guided');
        await keys('Tab');
        await page.setViewportSize({width:1920,height:1080});
        await wait(400);
        await snap('picker-wide');
        await page.setViewportSize({width:1280,height:800});
        await wait(400);
        await startDrill(0);
        await snap('start');
        // Track the white camera rectangle on the minimap independently of
        // unit animation. Its two long bright rows and columns mark the bounds.
        const camera = async (side=230) => {
            const {width,height} = page.viewportSize();
            const scale = height / 900;
            const size = Math.ceil(side*scale)+2;
            const inset = Math.floor(20*scale)-1;
            const png = await page.screenshot({clip:{x:width-inset-size,y:height-inset-size,width:size,height:size}});
            return page.evaluate(async data => {
                const im = await createImageBitmap(new Blob([Uint8Array.from(atob(data), c=>c.charCodeAt(0))]));
                const n = im.width;
                const ctx = new OffscreenCanvas(n,n).getContext('2d');
                ctx.drawImage(im,0,0);
                const pixels = ctx.getImageData(0,0,n,n).data;
                const x = Array(n).fill(0), y = Array(n).fill(0);
                for (let i=0; i<pixels.length; i+=4) {
                    if(pixels[i]>132 && pixels[i+1]>150 && pixels[i+2]>155 && pixels[i+2]>pixels[i]) {
                        x[(i/4)%n]++;
                        y[Math.floor(i/(4*n))]++;
                    }
                }
                return [x,y].map(axis => {
                    const lines = axis.flatMap((count,i)=>count>n*0.12 ? [i] : []);
                    if (lines.length<2) throw new Error('Cannot locate the viewport on the minimap');
                    return (lines[0]+lines.at(-1))/2;
                });
            },png.toString('base64'));
        };
        let prev = await camera();
        console.log('Camera start',prev);
        for (const [dir,x,y,axis,sign] of [['right',1236,390,0,1],['left',44,390,0,-1],['up',630,94,1,-1],['down',630,647,1,1]]) {
            await page.mouse.move(x,y);
            await wait(470);
            await page.mouse.move(600,420);
            await wait(140);
            const next = await camera();
            await snap('pan-'+dir);
            console.log(dir,next);
            assert((next[axis]-prev[axis])*sign>7, 'Camera did not pan '+dir);
            prev = next;
        }
        for (const [x,y] of [[630,25],[630,770],[16,100],[1266,698]]) {
            await page.mouse.move(x,y);
            await wait(310);
            assert.deepEqual(await camera(),prev, 'HUD should not pan at '+x+','+y);
        }
        await page.mouse.move(600,420);
        await page.keyboard.down('ArrowRight');
        await wait(490);
        await page.keyboard.up('ArrowRight');
        await wait(180);
        const right = await camera();
        assert(right[0]-prev[0]>7,'Arrow pan');
        await page.mouse.down({button:'middle'});
        await page.mouse.move(900,420,{steps:8});
        await page.mouse.up({button:'middle'});
        await wait(180);
        const drag = await camera();
        console.log('Right arrow',right,'Middle drag',drag);
        assert(right[0]-drag[0]>6,'Middle drag');
        // Start at the map centre, away from the camera clamps on either axis.
        // Express probes in logical canvas units for both 16:10 and 16:9.
        const probe = async (label,x,y,dx,dy,side=230) => {
            const {width,height} = page.viewportSize();
            const scale = height/900;
            const centre = (20+side/2)*scale;
            await page.mouse.click(width-centre,height-centre);
            await wait(170);
            const from = await camera(side);
            await page.mouse.move(x*scale,y*scale);
            await wait(470);
            await page.mouse.move(width/2,height/2);
            await wait(120);
            const to = await camera(side);
            console.log(label,from,to);
            for (const [axis,sign] of [dx,dy].entries()) {
                const delta = to[axis]-from[axis];
                assert(sign ? delta*sign>7 : Math.abs(delta)<=1,'Wrong pan direction at '+label+' axis '+axis);
            }
            // Undo the projection and the minimap scale to measure actual
            // camera travel. Allow a few frames of input/render variation.
            const distance = Math.hypot(to[0]-from[0],(to[1]-from[1])*0.68)*4200/(side*scale);
            const expected = 850*(0.470-0.075);
            if (dx || dy) assert(Math.abs(distance-expected)<expected*0.35,'Unexpected pan speed at '+label+' ('+distance+')');
        };
        await probe('above objectives',6,62,-1,-1);
        // Reset to one task and a two-line hint before more objectives open.
        await click(1250,30);
        await probe('below objectives',108,306,-1,-1);
        await click(100,89);
        await probe('below folded objectives',40,128,-1,-1);
        await probe('outside the default 128-unit band',132,400,0,0);
        await probe('inside the default 128-unit band',124,400,-1,0);
        await keys('F4','q','Control+1');
        await snap('pan-overlays');
        await probe('production tile',45,735,0,0);
        await probe('above production',108,610,-1,1);
        await probe('group button',1340,84,0,0);
        await probe('below groups',1335,210,1,-1);
        await probe('left of groups',1265,85,1,-1);
        for (const side of [230,288,345]) {
            if (side!==230) await keys('Alt+m');
            if (side===345) {
                await page.setViewportSize({width:2560,height:1440});
                await wait(400);
            }
            const {width,height} = page.viewportSize();
            const right = width*900/height;
            const left = right-side-34, top = 900-side-34;
            await probe('above minimap '+side,right-150,top-100,0,1,side);
            await probe('beside minimap '+side,left-105,top+50,1,0,side);
            await probe('minimap corner '+side,left-100,top-100,1,1,side);
            await probe('inside minimap '+side,left+30,top+30,0,0,side);
        }
        await keys('Alt+m');
        await page.setViewportSize({width:1280,height:800});
        await wait(400);
        await leave();
        await keys('Tab');
        await startDrill(7,true);
        await probe('guided objective',40,100,0,0);
        await probe('beside guided objective',638,193,-1,0);
        await probe('below guided objective',40,235,-1,-1);
        await leave();
        await keys('Tab');
        await click(912,40);
        await click(1348,245);
        await saveWhen('disable edge scrolling', d=>d.settings.edge===false);
        await click(528,40);
        await startDrill(0);
        const parked = await camera();
        await page.mouse.move(1279,390);
        await wait(450);
        assert.deepEqual(await camera(),parked,'Disabled edge moved the camera');
        await leave();
        await click(1347,40);
        await page.waitForFunction(() => !document.fullscreenElement);
        await click(912,40);
        await click(1348,245);
        await saveWhen('restore edge scrolling', d=>d.settings.edge===true);
        await click(528,40);
        await startDrill(0);
        const startPos = await camera();
        await page.mouse.move(1278,390);
        await wait(450);
        await page.mouse.move(1300,390);
        await wait(160);
        const outside = await camera();
        assert(outside[0]-startPos[0]>7,'Windowed pan');
        await wait(420);
        assert.deepEqual(await camera(),outside,'Camera kept moving outside the canvas');
        console.log('Windowed pan and pointer exit passed');
        assert.deepEqual(errors, []);
        console.log('Menu and pan checks passed');
        return;
    }
    if (process.argv.includes('--towns')) {
        await startDrill(11);
        // Open both queues and refill them while handling the two resource camps.
        const started = Date.now();
        await keys('F4','Shift+q','Shift+q');
        // Select each TC remotely through its production tile. If one of
        // the tiles selects both or swallows the rally, staffing will fail.
        for (const [x,y] of [[85,166],[270,208]]) {
            await click(x,740);
            await click(189,y);
            await click(720,450,'right');
        }
        await snap('towns-rally');
        await benchmark('Two Town Centers');
        await wait(Math.max(0, 17500 - (Date.now()-started)));
        await keys('F4','Shift+q','Shift+q');
        await wait(Math.max(0, 26500 - (Date.now()-started)));
        // The expansion redirects its next two villagers to the new mill.
        // Focus the TC through the queue and rally via the minimap, independent
        // of whether the village quota is still occupying the first HUD row.
        await page.mouse.dblclick(270/1.125,740/1.125);
        await wait(250);
        await snap('towns-focus');
        await click(1190+230*2300/4200,650+230*3110/4200,'right');
        await snap('towns-mill');
        const save = await saveWhen('two towns', d => d.runs?.length, 35000);
        const run = save.runs[0];
        await snap('towns-results');
        console.log(run.outcomes, run.stats);
        assert.equal(run.drill,11);
        assert.equal(run.mistakes,0);
        assert.equal(run.outcomes.length,4);
        assert.deepEqual(errors, []);
        return;
    }
    if (process.argv.includes('--hud')) {
        const resize = async (width,height,name) => {
            await page.setViewportSize({width,height});
            await wait(550);
            await snap(name);
        };
        await resize(1920,1080,'menu-wide');
        await resize(1280,800,'menu');
        await startDrill(13);
        await keys('Period','q');
        await snap('blocked');
        await click(46,87);
        await resize(1920,1080,'blocked-wide');
        await resize(1280,800,'folded');
        await click(393,796); // House in the first grid position.
        await click(972,580);
        await wait(500);
        await snap('resumed');
        await leave();
        await snap('after-leave');
        await startDrill(7);
        await keys('F4','Shift+q','w','Shift+c','Shift+w','F3','q','Control+x');
        await page.mouse.move(87,655);
        await wait(320);
        await snap('queues');
        await resize(1920,1080,'queues-wide');
        await resize(1280,800,'queues-normal');
        await benchmark('Three production queues');
        await keys('F4','n','q');
        await wait(4500);
        await snap('idle');
        await leave();
        await click(784,40);
        await snap('controls');
        await click(912,40);
        await snap('settings');
        await click(660,670);
        await saveWhen('hide queue', d => d.settings.global_queue === false);
        await click(660,670);
        await saveWhen('restore queue', d => d.settings.global_queue === true);
        await click(528,40);
        // From control groups, move up one row in Guided drills and start by keyboard.
        await keys('Tab','ArrowUp','Enter');
        await wait(900);
        assert((await title()).length > 500, 'Keyboard start failed');
        await snap('keyboard-start');
        await leave();
        assert.deepEqual(errors, []);
        console.log('HUD checks passed');
        return;
    }
    // Leave these partial attempts through the pause menu. None should be scored.
    for (const [index, chords] of [
        [15, ['Slash','Home','F4','Shift+q']],
        [9, ['1','Shift+1','2']],
        [10, ['Control+b','Control+1']],
        [16, ['Control+x','Control+1','Control+v','Control+2']],
        [11, ['F4','Shift+q','h','h']],
        [12, ['Shift+x','q','Shift+v','q']],
        [13, ['Period','q','q']],
        [14, ['Control+Period','Space','q']],
        [1, ['F4', 'Shift+q', 'Shift+x', 'q', 'Shift+v', 'q']],
        [2, ['Shift+c', 'w', 'w', 'Control+c', 'Control+1', 'x']],
        [3, ['F4', 'Shift+q', 'Control+c', 'Control+1', 'c']],
        [4, ['Space', 'Control+Shift+v', 'q', 'e']],
        [5, ['F3', 'q', 'Shift+x', 'a', 'Shift+v', 'a']],
        [6, ['Control+Shift+v', 't', 'q']],
        [7, ['Control+x', 'Control+1', 'Control+v', 'Shift+1', 'Control+x', 'Control+Alt+1', 'Control+c', 'Control+Shift+3']]
    ]) {
        const text = await startDrill(index);
        titles.add(text);
        await keys(...chords);
        if (index === 4) await click(720, 450); // Lumber camp centered on alert.
        if (index === 6) await click(1010, 477); // Landmark near home.
        if (index === 2 || index === 3) await click(905,460,'right');
        await wait(400);
        await snap('drill-' + index);
        if (index === 3 || index === 7) await benchmark(index === 3 ? 'Two fronts' : 'Control groups');
        await leave();
        console.log('Played scenario ID', index);
    }
    const sacred = await startDrill(0);
    titles.add(sacred);
    assert.equal(titles.size, 16, 'Repeated titles while navigating between scenarios');
    // The timer is stopped. Compare only the play area, excluding HUD and cursor.
    const field = async () => {
        // Keep hover feedback outside all three samples.
        await page.mouse.move(182,27);
        await wait(120);
        return page.screenshot({ clip: { x: 405, y: 115, width: 610, height: 470 } });
    };
    const original = await field();
    await click(1250, 40); // New run.
    await wait(550);
    const redeployed = await field();
    await snap('scenario-start');
    assert(!original.equals(redeployed), 'New run left the deployment unchanged');
    await click(1368, 42);
    await click(720, 450); // Restart this setup.
    await wait(550);
    assert(redeployed.equals(await field()), 'Restart changed the deployment');
    console.log('New run changed the field and restart preserved it');
    const began = Date.now();
    const at = async seconds => wait(Math.max(0, began + seconds * 1000 - Date.now()));
    await keys('F4', 'Shift+q');
    await snap('drill-0');
    // Use the same named landmarks as the editable camera layout. Objective
    // rows move as soon as the monks finish capturing, so don't hard-code them.
    const jumpOnMap = (x,y) => click(1190+230*x/4200,650+230*y/4200);
    const captureSite = async (slot,x,y) => {
        await jumpOnMap(x,y);
        await keys('Control+F' + slot);
        await selectBox(365, 450, 555, 550); // Monk below the local soldiers.
        await click(720, 450, 'right');
        await snap('site-' + slot);
    };
    await at(4.5);
    await captureSite(1,2350,850);
    await keys('Control+z','a'); // Move the local knights up the road to the archers.
    await click(1000,390);
    await benchmark('Sacred Sites');
    await at(13.5);
    await captureSite(2,3300,2750);
    await keys('Control+h', 'Shift+q'); // Refill the moving villager queue.
    await at(15.5);
    await jumpOnMap(1165,2320);
    await keys('Control+z','a');
    await click(870,640); // Intercept before the riders reach the mill.
    await page.mouse.move(640,400);
    await snap('home');
    await benchmark('Camera panning', true);
    await keys('Shift+F1', 'Shift+F2', 'Control+h','Shift+q');
    await at(31);
    // The last wave switches sites based on which force is weaker. Jump to
    // its alert and intercept south of the threatened site.
    await keys('Space','Control+z','a');
    await click(615,666);
    await page.mouse.move(640,400);
    await snap('counterattack');
    const complete = await saveWhen('scenario result', d => d.runs?.length, 100000);
    assert.equal(complete.runs.length, 1, 'An abandoned run was saved');
    const scenario = complete.runs[0];
    assert.equal(scenario.drill, 0);
    assert.equal(scenario.live, true);
    assert.equal(scenario.outcomes.length, 6);
    assert(parseFloat(scenario.stats['Town Center idle'])<=4,'TC idle past the final attack');
    const done = scenario.outcomes.filter(o => o.state === 'done');
    assert.equal(done.length, 6, JSON.stringify(scenario.outcomes));
    assert(scenario.outcomes.every(o => ['done','missed'].includes(o.state) && o.title && o.due > 0));
    assert.equal(scenario.mistakes, scenario.outcomes.length - done.length);
    console.log('Sacred Sites outcomes', scenario.outcomes.map(o => o.title + ' ' + o.state));
    await snap('scenario-results');
    await wait(800);
    await click(1308,607); // Repeat the final counterattack alone.
    await wait(600);await snap('repeat-objective');
    await click(31,29);await wait(350); // Return directly to the library.
    await click(376, 130); // Guided.
    await startDrill(7, true);
    await keys('Control+x', 'Control+1', 'Control+v', 'Shift+1', 'Control+x', 'Control+Alt+1');
    await selectBox(420, 334, 729, 530);
    await keys('Control+2', '2', 'a');
    await click(940,494);
    await keys('Control+c', 'Control+Shift+3', '1');
    await page.mouse.click(707,286,{button:'right'});
    const history = await saveWhen('guided control groups', d => d.runs?.length === 2);
    assert.equal(history.runs[0].drill,7);
    assert.equal(history.runs[0].live ?? false, false);
    assert.equal(history.runs[0].mistakes,0);
    assert.equal(history.runs[0].stats['Clean steps'],'7 / 7');
    assert.deepEqual(history.runs[1], scenario);
    console.log('Guided control groups, 7/7 steps, zero errors');
    await click(1347, 40);
    await page.waitForFunction(() => !document.fullscreenElement, null, {timeout:3000});
    await click(784, 40);
    for (const name of ['Titus', 'Dorf']) {
        const path = '.tools/' + name + '.rkp';
        if (!existsSync(path)) continue;
        const picker = page.waitForEvent('filechooser', {timeout: 4000});
        await wait(100);
        await click(1260,130);
        await (await picker).setFiles(path);
        const profile = await saveWhen(name + ' profile', d => d.name.startsWith(name));
        assert.deepEqual(profile.runs, history.runs);
        console.log('Imported', profile.name);
        await snap('profile-' + name);
        await keys('Escape');
    }
    await page.reload();
    await page.waitForSelector('#status', { state: 'detached', timeout: 90000 });
    await wait(350);
    assert.equal(await page.evaluate(() => document.fullscreenElement),null);
    // The new page must read and retain the profile and runs on its next save.
    await click(912,40);
    await click(558,203); // Toggle physical/logical layout.
    const restored = await saveWhen('settings after reload', d => d.settings.physical === false);
    assert.deepEqual(restored.runs, history.runs);
    if (existsSync('.tools/Dorf.rkp')) assert(restored.name.startsWith('Dorf'));
    await click(656, 40);
    await snap('history');
    await click(190, 262); // Review the second (scenario) entry.
    await snap('scenario-review');
    await click(1215, 130); // Start the recorded setup with the current profile.
    await wait(900);
    await snap('scenario-replay');
    assert(redeployed.equals(await field()), 'History replay changed the recorded deployment');
    assert.deepEqual(errors, []);
    console.log('Web checks passed');
}

(async () => {
    const browser = await chromium.launch({
        executablePath: process.env.CHROME,
        args: ['--enable-gpu', '--use-angle=gl']
    });
    try { await run(browser); } finally { await browser.close(); }
})().catch(e => { console.error(e); process.exitCode = 1; });
