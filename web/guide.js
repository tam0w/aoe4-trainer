// Editor-only UI. Portable instructions store action names. The key shown
// to the author and the key shown during play can come from different profiles.
window.renderGuide = ({form,goal,data,actions,node,button,edit,record,label,say}) => {
    if (!actions) return;
    const choices=Object.entries(actions).sort((a,b)=>a[1][0].localeCompare(b[1][0], 'en',{numeric:true}));
    // Keep the portable IDs out of the writing surface. Disambiguate
    // duplicate names, and accept existing files containing raw tokens.
    const displayNames=new Map(), ids=new Map();
    for(const [id,[name]] of choices){
        let unique=name;
        for(let i=2;ids.has(unique);i++)unique=name+' '+i;
        ids.set(unique,id);
        displayNames.set(id,unique);
    }
    const readable=text=>text.replace(/\[([a-z0-9_]+)\]/g,(token,id)=>displayNames.has(id)?'['+displayNames.get(id)+']':token);
    const encode=text=>text.replace(/\[([^\]]+)\]/g,(token,name)=>ids.has(name)?'['+ids.get(name)+']':token);
    const keyTitle=([name,key])=>name+' · '+(key==='—'?'Unbound':key);
    const commands=choices.map(([id,pair])=>[id,keyTitle(pair)]);
    const option=(parent,entries,value,caption)=>{
        const menu=node('select',parent);
        menu.setAttribute('aria-label',caption);
        for(const [id,name] of entries) node('option',menu,name).value=id;
        menu.value=value;
        return menu;
    };
    const preview=text=>text.replace(/\[([a-z0-9_]+)\]/g,(_,id)=>{
        const pair=Object.hasOwn(actions,id)?actions[id]:null;
        return pair?'['+(pair[1]==='—'?pair[0]+' · unbound':pair[1])+']':'[Unknown hotkey]';
    });
    // Preserve cursor position when users insert a hotkey in the middle of text.
    function insertKey(parent,field) {
        const add=option(parent,[['','Insert hotkey…'],...commands],'','Insert hotkey');
        add.className='insert-key wide';
        add.onchange=()=>{
            if (!add.value) return;
            const token='['+displayNames.get(add.value)+']';
            add.value='';
            if(field.value.length+token.length-field.selectionEnd+field.selectionStart>field.maxLength) {
                say('Shorten this instruction to fit the hotkey.');
                return;
            }
            field.setRangeText(token,field.selectionStart,field.selectionEnd,'end');
            field.dispatchEvent(new Event('input',{bubbles:true}));
            field.focus({preventScroll:true});
        };
    }
    const hint=form.querySelector('[name=hint]');
    hint.value=readable(goal.hint);
    hint.oninput=()=>edit(hint,()=>goal.hint=encode(hint.value.replace(/[\r\n\t]+/g,' ')));
    insertKey(form,hint);
    const panel=node('section',form,null,'guide wide');
    const placements=data.units.flatMap((u,i)=>u.enemy?[]:[[i,label(u,i)]]);
    const events=[['select','Placement selected'],['order','Order given'],['command','Command used'],['complete','Objective complete']];
    const update=(fn,active)=>{
        record();
        fn();
        if(!goal.guide?.length) delete goal.guide;
        draw(active);
    };
    function draw(active) {
        panel.replaceChildren();
        const rows=goal.guide||[];
        node('h2',panel,'Guided steps');
        if(!rows.length)node('small',panel,'The trainer suggests hotkeys automatically. Add steps to teach a specific sequence.');
        rows.forEach((row,i)=>{
            const summary=node('div',panel,null,'step-line');
            const title=button(summary,(i+1)+'. '+(preview(row.text)||'New instruction'),()=>draw(i===active?-1:i),'step-title');
            title.setAttribute('aria-expanded',String(i===active));
            title.title=title.textContent;
            if(i!==active)return;
            const fields=node('div',panel,null,'step-fields');
            const prompt=node('label',fields,'Instruction');
            const field=node('textarea',prompt);
            field.name='instruction';field.value=readable(row.text);field.maxLength=140;
            field.oninput=()=>{
                const text=field.value.replace(/[\r\n\t]+/g,' ');
                if(text!==field.value)field.value=text;
                edit(field,()=>row.text=encode(text));
                title.textContent=title.title=(i+1)+'. '+(preview(row.text)||'New instruction');
            };
            insertKey(fields,field);
            const event=option(node('label',fields,'Show until'),events.filter(([id])=>
                (id!=='complete'||i===rows.length-1) && (placements.length||!['select','order'].includes(id))),row.until,'Show until');
            event.onchange=()=>update(()=>{
                row.until=event.value;
                if(['select','order'].includes(row.until))row.subject??=placements[0][0];
                else delete row.subject;
                if(row.until==='command')row.command=row.text.match(/\[([a-z0-9_]+)\]/)?.[1] || commands[0][0];
                else delete row.command;
            },i);
            if(['select','order'].includes(row.until)){
                const placement=option(node('label',fields,'Placement'),placements,row.subject,'Guidance placement');
                placement.onchange=()=>update(()=>row.subject=Number(placement.value),i);
            }
            if(row.until==='command'){
                const action=option(node('label',fields,'Command'),commands,row.command,'Guidance command');
                action.onchange=()=>update(()=>row.command=action.value,i);
            }
            const buttons=node('div',fields,null,'bar');
            for(const [step,word] of [[-1,'Up'],[1,'Down']]){
                const pos=i+step;
                const b=button(buttons,word,()=>update(()=>[rows[i],rows[pos]]=[rows[pos],rows[i]],pos));
                b.disabled=!rows[pos]||row.until==='complete'||rows[pos]?.until==='complete';
            }
            button(buttons,'Remove step',()=>update(()=>rows.splice(i,1),i-1),'danger');
        });
        const add=button(panel,'+ Add step',()=>{
            const index=rows.length-Number(rows.at(-1)?.until==='complete');
            update(()=>{
                goal.guide=rows;
                rows.splice(index,0,{text:'',until: index===rows.length?'complete':'command',...(index===rows.length?{}:{command:commands[0][0]})});
            },index);
            panel.querySelector('textarea').focus();
        },'add-step');
        add.disabled=rows.length>=8;
    }
    draw(-1);
};
