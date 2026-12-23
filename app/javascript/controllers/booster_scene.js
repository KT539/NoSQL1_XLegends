import * as THREE from "three"

import {
  createBoosterModel,
  createEnvironment
} from "controllers/booster_model"

const DEPTH = 1.1

const { clamp, lerp } = THREE.MathUtils

const ease = t => (1 - Math.cos(Math.PI * t)) / 2

export class BoosterScene {
  constructor(host, boosters, onSelect, onError) {
    this.host = host
    this.boosters = boosters
    this.onSelect = onSelect

    this.index = 0
    this.position = 0
    this.pointer = null
    this.transition = null
    this.dirty = true

    this.reducedMotion = matchMedia(
      "(prefers-reduced-motion: reduce)"
    ).matches

    this.scene = new THREE.Scene()

    this.camera = new THREE.PerspectiveCamera(
      35, 1, .1, 50
    )

    this.renderer = new THREE.WebGLRenderer({
      alpha: true,
      antialias: true
    })

    this.renderer.setPixelRatio(
      Math.min(window.devicePixelRatio || 1, 2)
    )

    this.renderer.outputColorSpace = THREE.SRGBColorSpace
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping
    this.renderer.toneMappingExposure = 1.25

    this.canvas = this.renderer.domElement

    this.canvas.style.cssText =
      "display:block;width:100%;height:100%;touch-action:none;cursor:grab;user-select:none"

    this.canvas.classList.add(
      "outline-none",
      "focus-visible:outline-2",
      "focus-visible:outline-amber-400"
    )

    this.canvas.tabIndex = 0

    host.append(this.canvas)

    this.environment = createEnvironment(this.renderer)
    this.scene.environment = this.environment.texture

    this.scene.add(
      new THREE.HemisphereLight(0xe9f1ff, 0x6a6375, 1.5)
    )

    const key = new THREE.DirectionalLight(0xffefd4, 2.2)
    key.position.set(3, 5, 6)

    const fill = new THREE.DirectionalLight(0xa8caff, 1.4)
    fill.position.set(-4, 0, 3)

    this.scene.add(key, fill)

    this.model = createBoosterModel()

    const loader = new THREE.TextureLoader()

    this.packs = boosters.map((booster, index) => {
      const texture = loader.load(
        booster.texture,
        () => {
          this.dirty = true
        },
        undefined,
        () => {
          if (!this.disposed) onError(index)
        }
      )

      texture.colorSpace = THREE.SRGBColorSpace

      texture.anisotropy = Math.min(
        8,
        this.renderer.capabilities.getMaxAnisotropy()
      )

      const slot = new THREE.Group()

      const pack = this.model.create(
        texture,
        booster.color
      )

      slot.userData.index = index

      slot.add(pack)
      this.scene.add(slot)

      return {
        slot,
        pack,
        texture,
        x: 0,
        y: 0,
        returning: null
      }
    })

    this.ray = new THREE.Raycaster()
    this.cursor = new THREE.Vector2()

    this.events = new AbortController()

    const options = {
      signal: this.events.signal
    }

    this.canvas.addEventListener(
      "pointerdown",
      e => this.startDrag(e),
      options
    )

    this.canvas.addEventListener(
      "pointermove",
      e => this.drag(e),
      options
    )

    for (const type of [
      "pointerup",
      "pointercancel",
      "lostpointercapture"
    ]) {
      this.canvas.addEventListener(
        type,
        e => this.endDrag(e, type !== "pointerup"),
        options
      )
    }

    this.canvas.addEventListener("keydown", e => {
      if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return

      e.preventDefault()

      this.move(e.key === "ArrowLeft" ? -1 : 1)
    }, options)

    this.resizeObserver = new ResizeObserver(
      () => this.resize()
    )

    this.resizeObserver.observe(host)

    this.resize()
    this.notifySelection()

    this.last = performance.now()

    this.renderer.setAnimationLoop(
      now => this.animate(now)
    )
  }

  resize() {
    const w = Math.max(1, this.host.clientWidth)
    const h = Math.max(1, this.host.clientHeight)

    this.camera.aspect = w / h

    this.camera.position.z = Math.max(
      9,
      5.5 / this.camera.aspect
    )

    this.spacing = clamp(
      this.camera.aspect * 2.4,
      1.55,
      3.15
    )

    this.camera.updateProjectionMatrix()
    this.renderer.setSize(w, h, false)

    this.updateLayout()
  }

  updateLayout() {
    this.packs.forEach(({ slot }, i) => {
      const angle =
        (i - this.position) * 2 * Math.PI / this.packs.length

      const front = Math.cos(angle)
      const side = Math.sin(angle)

      slot.position.set(
        this.spacing * side,
        0,
        -DEPTH * (1 - front)
      )

      slot.rotation.y = -.35 * side
      slot.scale.setScalar(.90 + .10 * front)
    })

    this.dirty = true
  }

  notifySelection() {
    this.canvas.setAttribute(
      "aria-label",
      `${this.boosters[this.index].name} booster. Drag to rotate or use arrow keys to change collection.`
    )

    this.onSelect(this.index)
  }

  move(direction) {
    if (this.pointer || this.transition) return

    this.snapTo(this.position + direction)
  }

  snapTo(position) {
    this.onSelect(null)

    this.transition = {
      from: this.position,
      to: position,
      start: performance.now()
    }
  }

  hitIndex(event) {
    const rect = this.canvas.getBoundingClientRect()

    this.cursor.set(
      (event.clientX - rect.left) / rect.width * 2 - 1,
      -(event.clientY - rect.top) / rect.height * 2 + 1
    )

    this.scene.updateMatrixWorld(true)
    this.camera.updateMatrixWorld(true)

    this.ray.setFromCamera(this.cursor, this.camera)

    const slots = this.packs.map(p => p.slot)

    let object = this.ray.intersectObjects(
      slots,
      true
    )[0]?.object

    while (object && object.userData.index === undefined) {
      object = object.parent
    }

    return object?.userData.index
  }

  startDrag(event) {
    if (
      this.pointer ||
      this.transition ||
      event.button !== 0 ||
      !event.isPrimary
    ) return

    const rotate = this.hitIndex(event) === this.index

    this.pointer = {
      id: event.pointerId,
      rotate,
      x: event.clientX,
      y: event.clientY,
      startX: event.clientX,
      position: this.position
    }

    if (rotate) {
      const entry = this.packs[this.index]

      entry.returning = null
      entry.x = entry.pack.rotation.x
      entry.y = entry.pack.rotation.y
    } else {
      const focal = this.canvas.clientHeight / (
        2 * Math.tan(
          THREE.MathUtils.degToRad(this.camera.fov / 2)
        )
      )

      this.pointer.pixelsPerStep = Math.max(
        60,
        focal * this.spacing /
          (this.camera.position.z + DEPTH)
      )

      this.onSelect(null)
    }

    event.preventDefault()

    this.canvas.focus({ preventScroll: true })
    this.canvas.setPointerCapture(event.pointerId)
    this.canvas.style.cursor = "grabbing"
  }

  drag(event) {
    const p = this.pointer

    if (!p || event.pointerId !== p.id) return

    if (p.rotate) {
      const entry = this.packs[this.index]

      entry.y += (event.clientX - p.x) * .012

      entry.x = clamp(
        entry.x + (event.clientY - p.y) * .008,
        -Math.PI / 2,
        Math.PI / 2
      )
    } else {
      this.position =
        p.position -
        (event.clientX - p.startX) / p.pixelsPerStep

      this.updateLayout()
    }

    p.x = event.clientX
    p.y = event.clientY
  }

  endDrag(event, cancelled) {
    const p = this.pointer

    if (!p || event.pointerId !== p.id) return

    this.pointer = null

    if (this.canvas.hasPointerCapture(p.id)) {
      this.canvas.releasePointerCapture(p.id)
    }

    this.canvas.style.cursor = "grab"

    if (p.rotate) {
      const entry = this.packs[this.index]
      const { x, y } = entry.pack.rotation

      const turn = 2 * Math.PI

      entry.returning = {
        x,
        y,
        front: Math.round(y / turn) * turn,
        start: performance.now()
      }
    } else {
      const offset = this.position - p.position

      const steps = cancelled || Math.abs(offset) < .25
        ? 0
        : Math.sign(offset) * Math.max(
          1,
          Math.round(Math.abs(offset))
        )

      this.snapTo(p.position + steps)
    }
  }

  animate(now) {
    const dt = clamp(
      (now - this.last) / 1000,
      0,
      .05
    )

    this.last = now

    if (this.transition) {
      const a = this.transition

      const t = clamp(
        (now - a.start) / (this.reducedMotion ? 150 : 400),
        0,
        1
      )

      this.position = lerp(a.from, a.to, ease(t))

      if (t === 1) {
        const n = this.packs.length

        this.index = this.position = ((a.to % n) + n) % n
        this.transition = null

        this.notifySelection()
      }

      this.updateLayout()
    }

    for (const entry of this.packs) {
      const rotation = entry.pack.rotation

      if (entry.returning) {
        const a = entry.returning

        const t = clamp(
          (now - a.start) / (this.reducedMotion ? 300 : 950),
          0,
          1
        )

        rotation.x = lerp(a.x, 0, ease(t))
        rotation.y = lerp(a.y, a.front, ease(t))

        if (t === 1) {
          rotation.set(0, 0, 0)

          entry.x = entry.y = 0
          entry.returning = null
        }

        this.dirty = true

      } else if (
        rotation.x !== entry.x ||
        rotation.y !== entry.y
      ) {
        const smooth = 1 - Math.exp(-22 * dt)

        rotation.x = Math.abs(entry.x - rotation.x) < .0001
          ? entry.x
          : lerp(rotation.x, entry.x, smooth)

        rotation.y = Math.abs(entry.y - rotation.y) < .0001
          ? entry.y
          : lerp(rotation.y, entry.y, smooth)

        this.dirty = true
      }
    }

    if (this.dirty) {
      this.renderer.render(this.scene, this.camera)
      this.dirty = false
    }
  }

  dispose() {
    this.disposed = true

    this.events.abort()
    this.resizeObserver.disconnect()

    this.renderer.setAnimationLoop(null)

    if (
      this.pointer &&
      this.canvas.hasPointerCapture(this.pointer.id)
    ) {
      this.canvas.releasePointerCapture(this.pointer.id)
    }

    this.packs.forEach(({ texture }) => texture.dispose())

    this.model.dispose()
    this.environment.dispose()
    this.renderer.dispose()

    this.canvas.remove()
  }
}