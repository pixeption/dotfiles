import type { On } from 'claude-code'
import { expect, test } from 'claude-code/testing'
import type { Engine } from 'claude-code/testing'

const engine = (on: On) => {
  on('fs.stat', (_, e) => ({ value: { kind: 'file', size: 1, mtimeMs: 0, isLink: false, realPath: e.path } }))
  on('process.run', (_, e) => ({
    value: { exitCode: 0, stdout: e.argv[0] === 'sips' ? 'pixelWidth: 200\npixelHeight: 100' : '/home', stderr: '', isStdoutTruncated: false, isStderrTruncated: false },
  }))
  on('ui.render', ($, e) => {
    const { Text } = $.ui.resolve(e)
    return <Text>{e.component === 'ToolGroup' && e.props.isExpanded ? 'unfolded' : 'folded'}</Text>
  })
}

const call = (tool: string, input: unknown) => ({ tool, input, isRunning: false, isErrored: false, isInterrupted: false })

const mountGroup = ($: Engine, calls: ReturnType<typeof call>[]) =>
  $.ui.mount({ plugin: 'image-preview', surface: 'terminal', component: 'ToolGroup', props: { calls, isActive: false, isExpanded: false } })

test('a group of image reads unfolds into rows', async ($, on) => {
  engine(on)
  const ui = await mountGroup($, [call('Read', { file_path: '/a.png' }), call('Read', { file_path: '/b.jpg' })])
  expect((await ui.find({ type: 'Text' }))?.text).toBe('unfolded')
  await ui.unmount()
})

test('a group without images stays folded', async ($, on) => {
  engine(on)
  const ui = await mountGroup($, [call('Read', { file_path: '/a.ts' }), call('Grep', { pattern: 'x.png' })])
  expect((await ui.find({ type: 'Text' }))?.text).toBe('folded')
  await ui.unmount()
})

test('a SendUserFile row previews each image it sends', async ($, on) => {
  engine(on)
  const ui = await $.ui.mount({
    plugin: 'image-preview',
    surface: 'terminal',
    component: 'ToolUse',
    requestId: 't1',
    props: {
      tool_use_id: 't1',
      ...call('SendUserFile', { files: ['/a.png', '/notes.md', '/b.png'], status: 'normal' }),
    },
  })
  const images = await ui.findAll({ type: 'Image' })
  expect(images.map(i => i.props.alt)).toEqual(['/a.png', '/b.png'])
  await ui.unmount()
})
