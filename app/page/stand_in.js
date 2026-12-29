// What a page gets as "three" inside Panel Maker: the real one, but nothing is drawn. Only the model is wanted, so it works without a graphics card.
export * from 'three-itself';
import { Vector3 } from 'three-itself';
const any = new Proxy(function () {}, { get: (t, k) => k === 'then' ? undefined : k === Symbol.toPrimitive ? () => 0 : any, set: () => true, apply: () => any, construct: () => any });
const quiet = has => new Proxy(has, { get: (t, k) => k in t ? t[k] : any });
export class WebGLRenderer { constructor() { return quiet({ domElement: document.createElement('canvas') }); } }
export class OrbitControls { constructor() { return quiet({ target: new Vector3() }); } }
