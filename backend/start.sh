#!/bin/bash
source ~/anaconda3/bin/activate
conda activate arbiter
cd ~/Desktop/GovernedTriage/backend
TOKENIZERS_PARALLELISM=false python3 -c "
import api
api.app.run(host='127.0.0.1', port=5000, debug=False, use_reloader=False)
"
