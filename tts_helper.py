import asyncio
import os
import sys
import traceback

from edge_tts import Communicate

LOG = os.path.join(os.environ.get('TEMP', '.'), 'tts_helper_err.log')


async def main():
    text_path, voice, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
    with open(text_path, encoding='utf-8') as f:
        text = f.read()
    communicate = Communicate(text, voice)
    with open(out_path, 'wb') as f:
        async for chunk in communicate.stream():
            if chunk['type'] == 'audio':
                f.write(chunk['data'])
    return 'DONE'


if __name__ == '__main__':
    try:
        asyncio.run(main())
    except BaseException:
        with open(LOG, 'a', encoding='utf-8') as log:
            traceback.print_exc(file=log)
        sys.exit(1)
