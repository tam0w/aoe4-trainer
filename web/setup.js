// Render before Godot loads. Keep the file in memory until the game's parser is ready.
(() => {
    'use strict';
    const sections = /*CATALOG*/;
    const overlay = document.getElementById('status');
    const $ = id => document.getElementById(id);
    const form = $('early'), drop = $('drop'), file = $('rkp'), drill = $('drill');
    const submit = $('continue'), error = $('error');
    let callback, ready = false, touched = false, requested = false, busy = false;
    const changed = new Set();

    drill.add(new Option('Choose later', ''));
    for (const mode of ['live', 'guided']) {
        for (const section of sections) {
            const group = document.createElement('optgroup');
            group.label = (mode === 'guided' ? 'Guided · ' : '') + section.name;
            for (const d of section.drills) {
                if (mode === 'guided' && !d.guided) continue;
                group.append(new Option((mode === 'guided' ? 'Guided · ' : '') + d.name, mode + '-' + d.id));
            }
            if (group.children.length) drill.append(group);
        }
    }

    const folder = $('game-dir'), profiles = $('profile-choice'), configs = $('config-choice');
    const status = $('file-status');
    let candidates = [], approved = false, scanning = false, existing = null;
    const picked = field => field.value && field.value!=='skip' ? candidates[Number(field.value)] : null;
    // The trainer only knows whether a saved profile exists after Godot attaches.
    function fallback(field) {
        const type = field===profiles ? 'hotkeys' : 'settings';
        if (existing===null) return 'Skip '+type;
        return (existing ? 'Keep current ' : 'Use default ')+type;
    }
    function showAction() {
        for (const field of [profiles,configs]) {
            const skip = field.querySelector('option[value="skip"]');
            if (skip) skip.text = fallback(field);
        }
        if (requested) return;
        const pending = [profiles,configs].find(field=>field.options.length && !field.value);
        submit.disabled = !!pending;
        if (pending) submit.textContent = pending===profiles ? 'Choose a hotkey profile' : 'Choose a settings file';
        else if (picked(configs)) submit.textContent = approved ? 'Apply and continue' : 'Review settings';
        else if (picked(profiles)) submit.textContent = 'Import hotkeys and continue';
        else if (existing===null) submit.textContent = 'Continue without importing';
        else submit.textContent = existing ? 'Continue with current hotkeys' : 'Continue with default hotkeys';
    }
    function refresh() {
        approved = false;
        $('changes').hidden = true;
        error.hidden = true;
        submit.disabled = requested = false;
        form.classList.remove('waiting');
        showAction();
    }
    function reject(reason) {
        busy = form.inert = false;
        refresh();
        error.hidden = false;
        error.textContent = reason;
    }
    function updateStatus(text) {
        status.textContent = text;
        $('filename').textContent = candidates.length ? 'Change folder' : 'Choose AoE IV folder';
        $('filehint').hidden = candidates.length>0;
        $('remove').hidden = !candidates.length;
    }
    function selectFiles(list, fromFolder=false) {
        if (!list.length) {
            if (fromFolder) resetFiles('No AoE IV files found in this folder.');
            return reject('Choose a .rkp profile, configuration_system.lua or configuration_user.lua.');
        }
        // Picking a second file manually keeps the other type already chosen.
        const previous = [picked(profiles),picked(configs)];
        const hasProfiles = list.some(entry=>entry.kind==='profile');
        const hasConfigs = list.some(entry=>entry.kind!=='profile');
        if (!fromFolder) list.push(...candidates.filter(entry=>entry.kind==='profile' ? !hasProfiles : !hasConfigs));
        candidates = list;
        for (const [field, isProfile] of [[profiles,true],[configs,false]]) {
            const skipped = field.value==='skip' && !fromFolder && !(isProfile ? hasProfiles : hasConfigs);
            field.replaceChildren(new Option(fallback(field),'skip'));
            const matches = candidates.filter(entry=>(entry.kind==='profile')===isProfile);
            field.parentElement.hidden = !matches.length;
            for (const entry of matches) {
                const name = entry.path.split('/').pop();
                const label = matches.some(other=>other!==entry && other.path.split('/').pop()===name) ? entry.path : name;
                field.add(new Option(label,String(candidates.indexOf(entry))));
            }
            const systems = matches.filter(entry=>entry.kind==='system');
            const keep = matches.find(entry=>previous.includes(entry));
            const choice = keep || (matches.length===1 ? matches[0] : systems.length===1 ? systems[0] : null);
            if (choice && !skipped) field.value = String(candidates.indexOf(choice));
            else if (!choice && matches.length>1) {
                const prompt = new Option(isProfile ? 'Choose a profile…' : 'Choose a settings file…','');
                prompt.disabled = true;
                field.prepend(prompt);
                if (!skipped) field.value = '';
            }
        }
        const count = (n,type) => n+' '+type+(n===1 ? '' : 's');
        const keys = candidates.filter(entry=>entry.kind==='profile').length;
        const settings = candidates.length-keys;
        const types = [keys && count(keys,'hotkey profile'),settings && count(settings,'settings file')].filter(Boolean);
        let message = types.join(' and ');
        if (fromFolder) {
            message = 'Found '+message+'.';
            if (!keys) message += ' No hotkey profile found.';
            if (!settings) message += ' No settings file found.';
        } else message += ' added.';
        updateStatus(message);
        refresh();
    }
    function resetFiles(message='No files selected') {
        candidates = [];
        for (const field of [profiles,configs]) {
            field.replaceChildren();
            field.parentElement.hidden = true;
        }
        updateStatus(message);
        refresh();
    }
    for (const type of ['pointerdown','focusin','dragenter','change']) {
        form.addEventListener(type, () => { touched = true; });
    }
    form.addEventListener('change', e => changed.add(e.target.id));
    profiles.onchange = configs.onchange = refresh;
    drop.onclick = async () => {
        if (scanning) return;
        if (typeof window.showDirectoryPicker !== 'function') {
            if ('webkitdirectory' in folder) folder.click();
            else file.click();
            return;
        }
        scanning = true;
        try {
            const root = await window.showDirectoryPicker({id:'aoe4',mode:'read',startIn:'documents'});
            error.hidden = true;
            status.textContent = 'Searching '+root.name+'…';
            form.inert = true;
            selectFiles(await gameFiles.scan(root),true);
        } catch (e) {
            if (e.name!=='AbortError' || form.inert) {
                resetFiles('Couldn’t check this folder.');
                reject('Allow folder access or choose the files individually.');
            }
        } finally {
            scanning = form.inert = false;
            finish();
        }
    };
    $('manual').onclick = () => file.click();
    for (const source of [file,folder]) source.onchange = () => {
        if (source.files.length) selectFiles(gameFiles.fromList(source.files,source===folder),source===folder);
        source.value = '';
    };
    $('remove').onclick = () => { resetFiles(); drop.focus(); };
    form.ondragover = e => { e.preventDefault(); drop.classList.add('dragging'); };
    form.ondragleave = e => { if (!form.contains(e.relatedTarget)) drop.classList.remove('dragging'); };
    form.ondrop = e => {
        e.preventDefault();
        drop.classList.remove('dragging');
        if (!busy && !scanning) selectFiles(gameFiles.fromList(e.dataTransfer.files,false));
    };

    async function bytes(entry) {
        if (!entry) return null;
        const source = entry.file || await entry.handle.getFile();
        if (source.size===0 || source.size>4194304) throw new Error('Invalid size');
        return source.arrayBuffer();
    }
    async function finish() {
        if (!ready || !callback || !requested || busy || scanning) return;
        busy = form.inert = true;
        const [mode, id] = drill.value.split('-');
        let data;
        try {
            data = await Promise.all([bytes(picked(profiles)),bytes(picked(configs))]);
        } catch {
            reject('Choose readable, nonempty files up to 4 MB each.');
            return;
        }
        callback(data[0], $('edge').checked, $('exclusive').checked, mode, Number(id || 0), data[1], approved);
    }
    submit.onclick = () => {
        error.hidden = true;
        requested = submit.disabled = true;
        form.classList.add('waiting');
        submit.textContent = ready ? 'Checking files…' : 'Waiting for trainer…';
        finish();
    };

    window.PracticeSetup = {
        attach(handler, edge, exclusive, returning, reopened=false) {
            callback = handler;
            existing = returning || reopened;
            showAction();
            if (!changed.has('edge')) $('edge').checked = edge;
            if (!changed.has('exclusive')) $('exclusive').checked = exclusive;
            if (returning && !touched) requested = true;
            queueMicrotask(finish);
        },
        reopen(handler, edge, exclusive) {
            // The canvas alone occupies the fullscreen layer.
            if (document.fullscreenElement) document.exitFullscreen().catch(() => {});
            document.body.append(overlay);
            changed.clear();
            touched = true;
            busy = form.inert = false;
            drill.value = '';
            resetFiles();
            this.attach(handler,edge,exclusive,false,true);
            drop.focus();
        },
        started() {
            ready = true;
            $('setup-load').hidden = true;
            finish();
        },
        reject,
        review(summary) {
            busy = form.inert = false;
            refresh();
            approved = true;
            $('changes').textContent = summary;
            $('changes').hidden = false;
            submit.textContent = 'Apply and continue';
        },
        complete() {
            callback = null;
            file.value = '';
            resetFiles();
            overlay.remove();
            $('canvas').focus();
        }
    };
})();
