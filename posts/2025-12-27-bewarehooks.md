---
title:
  Beware! If you make custom React hooks, eslint-plugin-react-hooks may not
  catch some issues
date: 2025-12-27
---

_Update Dec 2026: I revisited this post with Claude. The original version ended
without a good suggestion, so we added the fixes and the lint rule._

**TL;DR:** if a custom hook takes an object and puts it in a useEffect
dependency array, a caller that passes `{ role: 'admin' }` inline can cause an
infinite loop, and eslint-plugin-react-hooks doesn't warn about it. You can (a)
pull the primitive fields out of the object and depend on those, (b) use a
fetching library like TanStack Query, or (c) add a small custom lint rule,
included below, that finds these hooks for you.

I am reporting to you live from the debugging session...A useEffect has
triggered in an infinite loop in my code.

## A useEffect bug contributed to a Cloudflare outage

This type of issue is something probably everyone has seen. Even Cloudflare saw
this bug in Sept 2025, and it caused some big troubles

> The incident’s impact stemmed from several issues, but the immediate trigger
> was a bug in the dashboard. This bug caused repeated, unnecessary calls to the
> Tenant Service API. The API calls were managed by a React useEffect hook, but
> we mistakenly included a problematic object in its dependency array. Because
> this object was recreated on every state or prop change, React treated it as
> “always new,” causing the useEffect to re-run each time. As a result, the API
> call executed many times during a single dashboard render instead of just
> once. This behavior coincided with a service update to the Tenant Service API,
> compounding instability and ultimately overwhelming the service, which then
> failed to recover.
>
> Source:
> https://blog.cloudflare.com/deep-dive-into-cloudflares-sept-12-dashboard-and-api-outage/

Maybe interestingly, their "takeaways" going forward did not include more static
analysis of React to identify issues like this. Their takeaways were to try to
narrow the blast radius of things like this by "Reducing impact" and "Improving
visibility". That is fine, every postmortem has a complex set of conditions that
leads to failure, but could this issue have been caught at compile time? (the
best time!)

## eslint-plugin-react-hooks misses objects passed to custom hooks

The critical reader may slap their forehead and say...you may not NEED a
useEffect! don't you know?
([You Might Not Need an Effect](https://react.dev/learn/you-might-not-need-an-effect))

Sometimes you just do though (but see the TanStack Query section below). Ok
moving on

Let's see what eslint-plugin-react-hooks can help catch

```typescript
useEffect(() => {}, [new Number(94)])
```

This produces

```
  warning  React Hook useEffect has a complex expression in the dependency array. Extract it to a separate variable so it can be statically checked  react-hooks/exhaustive-deps

```

What about

```typescript
const num = new Number(94)
useEffect(() => {}, [num])
```

This says

```
  warning  The 'num' object construction makes the dependencies of useEffect Hook (at line 11) change on every render. Move it inside the useEffect callback. Alternatively, wrap the initialization of 'num' in its own useMemo() Hook  react-hooks/exhaustive-deps
```

But what about...

```tsx
import { useEffect, useState } from 'react'

interface User {
  id: string
  name: string
}

function useFetchUsers(params: { role: string; active: boolean }) {
  const [users, setUsers] = useState<User[]>([])
  useEffect(() => {
    fetch(`/api/users?role=${params.role}&active=${params.active}`)
      .then(r => r.json())
      .then(setUsers)
  }, [params])
  return users
}

function UserList() {
  const users = useFetchUsers({ role: 'admin', active: true })
  return (
    <ul>
      {users.map(u => (
        <li key={u.id}>{u.name}</li>
      ))}
    </ul>
  )
}

export default UserList
```

This is an infinite loop because `{ role: 'admin', active: true }` creates a new
object on every render, and we are not informed by the lint rule because the
dependency is inside a custom hook: it checks `[params]` without looking at what
`UserList` passes in. The result: your API gets hammered endlessly

## Fix: depend on the primitive fields, not the object

The hook only needs `role` and `active`, so destructure them and put those in
the dependency array

```tsx
function useFetchUsers({ role, active }: { role: string; active: boolean }) {
  const [users, setUsers] = useState<User[]>([])
  useEffect(() => {
    fetch(`/api/users?role=${role}&active=${active}`)
      .then(r => r.json())
      .then(setUsers)
  }, [role, active])
  return users
}
```

React compares dependencies with `Object.is`, so two `'admin'` strings are equal
but two `{ role: 'admin' }` objects are not. The caller can keep passing an
inline object and doesn't have to know anything about it. With a mocked fetch
that returns right away, the original component made around 3,000 requests in
one second, and this one made 1.

The React docs recommend this too, see
[Read primitive values from objects](https://react.dev/learn/removing-effect-dependencies#read-primitive-values-from-objects)

You could also tell the caller to wrap the object in `useMemo`, but then every
caller has to remember to do it, and nothing warns the one that forgets.

## For data fetching, TanStack Query avoids the problem

If the effect is just fetching data, you may really not need the effect

```tsx
function useFetchUsers(params: { role: string; active: boolean }) {
  const { data = [] } = useQuery<User[]>({
    queryKey: ['users', params],
    queryFn: () =>
      fetch(`/api/users?role=${params.role}&active=${params.active}`).then(r =>
        r.json(),
      ),
  })
  return data
}
```

The `queryKey` is
[hashed by its contents](https://tanstack.com/query/latest/docs/framework/react/guides/query-keys),
so a new object with the same values is the same query, and this version also
made 1 request.

## React Compiler stops the loop, but only if the caller is compiled

Compiling the original component with React Compiler also got it down to 1
request, because the compiler memoizes the inline object in `UserList`. That
only helps if the calling component gets compiled though, and the
[React docs](https://react.dev/learn/react-compiler/introduction) still point to
`useMemo` as the way to be sure an effect dependency doesn't change.

## A custom lint rule can catch objects passed to custom hooks

Things like typescript eliminate huge classes of bugs via static analysis, and
typescript-eslint is able to push it even further by adding typed lints, but
what about this class of bugs?

eslint-plugin-react-hooks 7.1.1 reports nothing for the original component, even
with the `recommended-latest` config. But with typed lints, a rule can look for
a useEffect dependency that is (1) a parameter of a custom hook and (2) an
object, array or function

```js
// hook-param-deps.js
import { ESLintUtils } from '@typescript-eslint/utils'
import ts from 'typescript'

const objectFlags =
  ts.TypeFlags.Object |
  ts.TypeFlags.NonPrimitive | // the `object` keyword
  ts.TypeFlags.TypeParameter |
  ts.TypeFlags.Any |
  ts.TypeFlags.Unknown

function isObject(type) {
  if (type.isUnion()) {
    return type.types.some(isObject)
  } else if (type.isIntersection()) {
    return type.types.every(isObject)
  } else {
    // refs are objects too, but they stay the same between renders
    return (
      (type.flags & objectFlags) !== 0 &&
      !type.symbol?.name.endsWith('RefObject')
    )
  }
}

function isHook(fn) {
  const name = fn.id?.name ?? fn.parent.id?.name
  return /^use[A-Z]/.test(name ?? '')
}

export default {
  meta: {
    type: 'problem',
    schema: [],
    messages: {
      unstable:
        "'{{name}}' is an object passed to a custom hook. If the caller creates it during render, this effect runs on every render",
    },
  },
  create(context) {
    const services = ESLintUtils.getParserServices(context)

    function isHookParam(dep) {
      let node = dep
      // params.options.foo -> params
      while (node.type === 'MemberExpression') {
        node = node.object
      }
      return context.sourceCode
        .getScope(node)
        .references.find(r => r.identifier === node)
        ?.resolved?.defs.some(d => d.type === 'Parameter' && isHook(d.node))
    }

    return {
      CallExpression(node) {
        const name = node.callee.property?.name ?? node.callee.name
        if (name === 'useEffect' || name === 'useLayoutEffect') {
          for (const dep of node.arguments[1]?.elements ?? []) {
            if (isHookParam(dep) && isObject(services.getTypeAtLocation(dep))) {
              context.report({
                node: dep,
                messageId: 'unstable',
                data: { name: context.sourceCode.getText(dep) },
              })
            }
          }
        }
      },
    }
  },
}
```

And to turn it on

```js
// eslint.config.js
import tseslint from 'typescript-eslint'
import hookParamDeps from './hook-param-deps.js'

export default [
  {
    files: ['**/*.ts', '**/*.tsx'],
    languageOptions: {
      parser: tseslint.parser,
      parserOptions: { projectService: true },
    },
    plugins: { local: { rules: { 'hook-param-deps': hookParamDeps } } },
    rules: { 'local/hook-param-deps': 'error' },
  },
]
```

On the original component it says

```
  14:7  error  'params' is an object passed to a custom hook. If the caller creates it during render, this effect runs on every render  local/hook-param-deps
```

The rule checks the hook and not the caller, so it also catches
`const params = {...}; useFetchUsers(params)`.

There are false positives, because the rule can't tell whether a caller really
passes a new object each time. In the JBrowse codebase it reports 29
dependencies across about 90 effects, and about half of those are a long-lived
`model` object that is fine to depend on. Those need an eslint-disable-next-line
or an exception for that type in `isObject`. The rule also misses some cases,
like objects that come in as component props, or a hook that does
`const { options } = params` in its body and then depends on `options`.

## Footnote 1: exhaustive-deps can check some custom hooks

I was alerted to the fact that eslint-plugin-react-hooks actually allows you to
check custom hooks that take a dependency array (not the case above) with
exhaustive-deps with advanced configuration
https://www.npmjs.com/package/eslint-plugin-react-hooks however it also
recommends to just not do this

## Footnote 2: Banning all non-primitive dependencies is too noisy

A simpler rule would be to report every useEffect dependency that isn't a
primitive, wherever it comes from. That catches this bug too, but in JBrowse it
makes about 90 reports instead of 29, and many of them are refs and functions
that don't change between renders.
