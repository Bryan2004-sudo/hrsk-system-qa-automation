import json
import sys
from datetime import datetime, timezone
from .local import verify, command, COMPOSE, REPORTS

if __name__=='__main__':
    verify()
    stamp=datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    images={}
    for service in ('api','db'):
        cid=command(COMPOSE+['ps','-q',service]).stdout.strip()
        image=command(['docker','inspect','--format','{{.Image}}',cid]).stdout.strip()
        obj=json.loads(command(['docker','image','inspect',image]).stdout)[0]
        images[service]={'id':obj['Id'],'repo_digests':obj.get('RepoDigests',[]),'diff_ids':obj['RootFS']['Layers']}
    inventory={'utc':stamp,'python':sys.version,'docker':command(['docker','--version']).stdout.strip(),'compose':command(['docker','compose','version']).stdout.strip(),'services':command(COMPOSE+['ps']).stdout,'images':images,'php':command(COMPOSE+['exec','-T','api','php','-v']).stdout,'mariadb':command(COMPOSE+['exec','-T','db','mariadb','--version']).stdout,'apache':command(COMPOSE+['exec','-T','api','apache2ctl','-v']).stdout,'composer_platform':command(COMPOSE+['exec','-T','api','composer','--working-dir=/opt/hrsk','check-platform-reqs','--no-dev']).stdout}
    (REPORTS/f'environment-{stamp}.json').write_text(json.dumps(inventory,indent=2),encoding='utf-8'); print(inventory['php']); print('Final QA isolation and API preflight passed.')
