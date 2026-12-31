'use strict'

const percent = x => (x * 100).toFixed(1) + '%'
const delta = x => (x > 0 ? '+' : '') + (x * 100).toFixed(1) + ' pp'
const sum = values => values.reduce((a, b) => a + b, 0)
const count = (rows, test) => rows.filter(test).length

function evaluate({tickets}, filter) {
  const rows = tickets.map(([id, expected, old, next]) => {
    const status = old === expected ? (next === expected ? '通过' : '退化') : (next === expected ? '修复' : '均错')
    return [id, expected, old, next, status]
  })
  const accuracy = i => percent(count(rows, row => row[1] === row[i]) / rows.length)
  const total = status => count(rows, row => row[4] === status)
  const filters = {all:'全部',regressed:'退化',fixed:'修复',failed:'均错'}
  return {
    title:'工具调用准确率', context:'01   /   AGENT EVALUATION     ·     ' + tickets.length + ' 条售后工单',
    metrics:[['v17',accuracy(2)],['v18',accuracy(3)],['新增退化',total('退化')],['已修复',total('修复')]],
    filters, columns:['工单','期望工具','v17','v18','变化'],
    rows:rows.filter(row => !filter || row[4] === filters[filter]),
    method:'顶部指标始终基于全部工单。退化指 v17 正确、v18 错误。请逐条检查新增的退款调用。'
  }
}

function p95(values) {
  return [...values].sort((a,b) => a - b)[Math.ceil(values.length * .95) - 1]
}

function latency({requests}, filter, budget) {
  const rows = requests.map(([before, after, db], i) => [
    'R-' + (101 + i), before, after, db, percent(db / after), after > budget ? '超预算' : '达标'
  ]).sort((a,b) => b[2] - a[2])
  const slow = rows.filter(row => row[2] > budget)
  const db = rows.filter(row => row[3] / row[2] >= .5)
  const value = i => p95(rows.map(row => row[i])) + ' ms'
  return {
    title:'搜索接口耗时', context:'02   /   GET /search     ·     ' + rows.length + ' 组配对请求',
    metrics:[['发布前 P95',value(1)],['发布后 P95',value(2)],['预算',budget + ' ms'],['超预算请求',slow.length]],
    filters:{all:'全部',slow:'超预算',db:'数据库占比 ≥ 50%'},
    columns:['请求','发布前 (ms)','发布后 (ms)','数据库 (ms)','数据库占比','发布后'],
    rows:filter === 'db' ? db : filter === 'slow' ? slow : rows,
    method:'顶部 P95 取全部请求升序第 ⌈0.95 × 样本数⌉ 项。占比为数据库耗时除以发布后总耗时。两个筛选条件相互独立。'
  }
}

function experiment({devices}, filter) {
  const selected = devices.filter(row => !filter || row[0] === filter)
  const total = i => sum(selected.map(row => row[i]))
  const a = total(2) / total(1), b = total(4) / total(3)
  const filters = {all:'全部设备',mobile:'移动端',desktop:'桌面端'}
  return {
    title:'首次创建项目转化率', context:'03   /   ONBOARDING     ·     首次曝光后 24 小时',
    metrics:[['A 组',percent(a)],['B 组',percent(b)],['绝对变化',delta(b-a)],['相对提升',a ? percent((b-a)/a) : '—']],
    filters, columns:['设备','A 曝光','A 创建','B 曝光','B 创建','绝对变化'],
    rows:selected.map(([device, usersA, madeA, usersB, madeB]) =>
      [filters[device], usersA, madeA, usersB, madeB, delta(madeB/usersB - madeA/usersA)]),
    method:'按选择范围汇总去重用户数，再用创建人数除以曝光人数。设备分组互斥。pp 表示百分点。这里只做描述性比较，未检验统计显著性。'
  }
}

const reports = {eval:evaluate, api:latency, ab:experiment}
function report(hash, data, budget = 800) {
  const [key, filter] = hash.replace(/^#/, '').split('/')
  const name = Object.hasOwn(reports,key) ? key : 'eval'
  const summary = reports[name](data, undefined, budget)
  const view = Object.hasOwn(summary.filters,filter) ? filter : 'all'
  const current = view === 'all' ? summary : reports[name](data, view, budget)
  return {...current, name, view}
}

function markdown(result) {
  const row = cells => '| ' + cells.join(' | ') + ' |'
  return ['# ' + result.title + ' · ' + result.filters[result.view], '', 'Branch 本地模拟数据', '',
    ...result.metrics.map(([name,value]) => '- ' + name + ' ' + value), '',
    row(result.columns),row(result.columns.map(() => '---')),...result.rows.map(row),'',
    result.method,'','## 复查记录','','- 观察','- 证据','- 下一步',''].join('\n')
}

function render() {
  const $ = selector => document.querySelector(selector)
  const el = (tag, value) => {
    const node = document.createElement(tag)
    if (value !== undefined) node.textContent = value
    return node
  }
  const budget = $('#budget')
  const result = report(location.hash, samples, budget.checkValidity() ? budget.valueAsNumber : 800)
  const {name, title, context, metrics, filters, view, columns, rows, method} = result
  document.title = title + ' · Branch'
  $('h1').textContent = title
  $('#context').textContent = context
  for (const link of document.querySelectorAll('header a')) {
    if (link.hash === '#' + name) link.setAttribute('aria-current','page')
    else link.removeAttribute('aria-current')
  }
  $('#metrics').replaceChildren(...metrics.map(([key, value]) => {
    const card = el('article',key)
    card.append(el('b',value))
    return card
  }))
  $('#filters').replaceChildren(...Object.entries(filters).map(([id,label]) => {
    const link = el('a',label)
    link.href = '#' + name + (id === 'all' ? '' : '/' + id)
    if (id === view) link.setAttribute('aria-current','page')
    return link
  }))
  $('label').hidden = name !== 'api'
  const head = el('tr')
  head.append(...columns.map(title => el('th',title)))
  $('thead').replaceChildren(head)
  $('tbody').replaceChildren(...rows.map(values => {
    const tr = el('tr')
    tr.append(...values.map(value => el('td',value)))
    const status = values.at(-1)
    if (['退化','超预算'].includes(status)) tr.className = 'warn'
    if (status === '修复') tr.className = 'good'
    return tr
  }))
  if (!rows.length) {
    const tr = el('tr'), cell = el('td','没有符合条件的记录')
    cell.colSpan = columns.length
    tr.append(cell)
    $('tbody').append(tr)
  }
  $('#method').textContent = method
  $('#export').onclick = () => {
    const link = el('a')
    link.download = 'branch-' + name + '-' + view + '.md'
    link.href = URL.createObjectURL(new Blob([markdown(result)], {type:'text/markdown;charset=utf-8'}))
    link.click()
    setTimeout(() => URL.revokeObjectURL(link.href), 1000)
  }
}

if (typeof module !== 'undefined') module.exports = {report, markdown}
else {
  window.addEventListener('hashchange',render)
  document.querySelector('#budget').onchange = event => {
    if (!event.target.checkValidity()) event.target.value = 800
    render()
  }
  render()
}
