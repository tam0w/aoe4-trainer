// A browser can only inspect a directory chosen by the player. Probe known
// subdirectories only. Never walk the user's entire home or Steam library.
const gameFiles = (() => {
    const game = 'Age of Empires IV', prefix = 'compatdata/1466860/pfx/drive_c/users/steamuser';
    const roots = ['', game, 'My Games/'+game, 'Documents/My Games/'+game,
        'OneDrive/Documents/My Games/'+game, 'drive_c/users/steamuser/Documents/My Games/'+game,
        'pfx/drive_c/users/steamuser/Documents/My Games/'+game,
        ...['steamapps/'+prefix,prefix,'.steam/steam/steamapps/'+prefix,'.local/share/Steam/steamapps/'+prefix,
            '.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/'+prefix]
            .map(p=>p+'/Documents/My Games/'+game)];
    const match = path => {
        const parts = path.split('/');
        const name = parts.pop();
        if (/\.rkp$/i.test(name) && (!parts.length || parts.at(-1).toLowerCase()==='keybindingprofiles')) {
            return 'profile';
        }
        if (/^configuration_system\.lua$/i.test(name)) return 'system';
        if (/^configuration_user\.lua$/i.test(name)) return 'user';
        return '';
    };
    const directories = ['keyBindingProfiles','Users'];
    function fromList(files, folder) {
        const found = [];
        for (const file of files) {
            const path = folder ? file.webkitRelativePath.split('/').slice(1).join('/') : file.name;
            const kind = match(path);
            if (!kind) continue;
            if (folder && !roots.some(root => {
                const prefix = root ? root+'/' : '';
                if (!path.toLowerCase().startsWith(prefix.toLowerCase())) return false;
                const relative = path.slice(prefix.length);
                return !relative.includes('/') || /^keybindingprofiles\/[^/]+\.rkp$/i.test(relative)
                    || /^users\/[^/]+\/configuration_user\.lua$/i.test(relative);
            })) continue;
            found.push({kind,path,file});
        }
        return found;
    }
    async function subdir(parent, path) {
        try {
            for (const segment of path.split('/')) parent = await parent.getDirectoryHandle(segment);
            return parent;
        } catch { return null; }
    }
    async function scan(chosen) {
        const found = [];
        async function collect(dir, prefix, type) {
            if (!dir) return;
            for await (const entry of dir.values()) {
                if (entry.kind !== 'file') continue;
                const kind = match(entry.name);
                if (kind && (!type || kind===type)) found.push({kind,path:prefix+entry.name,handle:entry});
            }
        }
        for (const path of roots) {
            const root = path ? await subdir(chosen,path) : chosen;
            if (!root) continue;
            const prefix = path ? path+'/' : '';
            await collect(root,prefix);
            await collect(await subdir(root,directories[0]), prefix+'keyBindingProfiles/', 'profile');
            const users = await subdir(root,directories[1]);
            if (users) for await (const user of users.values()) {
                if (user.kind==='directory') await collect(user,prefix+'Users/'+user.name+'/','user');
            }
        }
        return found;
    }
    return {fromList,scan};
})();
