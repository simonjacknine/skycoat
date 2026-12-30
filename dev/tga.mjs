// Preserve the original repack command for existing authoring scripts.
import {pathToFileURL} from 'node:url'
import {main} from './pipeline/tga.mjs'
export * from './pipeline/tga.mjs'

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) main()
