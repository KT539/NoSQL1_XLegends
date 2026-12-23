import * as THREE from "three"

import {
  createBoosterModel,
  createEnvironment
} from "controllers/booster_model"

const DEPTH = 1.1
const CARD_HEIGHT = 2.1
const CARD_WIDTH = CARD_HEIGHT * 178.5827 / 249.4488

const { clamp, lerp } = THREE.MathUtils

const ease = t => (1 - Math.cos(Math.PI * t)) / 2

export class BoosterScene {
  constructor(host, boosters, onSelect, onError, openingMode = false, initialIndex = 0, onOpen = () => {}) {
    this.host = host
    this.openingMode = openingMode
    this.boosters = boosters
    this.onSelect = onSelect
    this.onOpen = onOpen

    this.index = clamp(initialIndex, 0, Math.max(0, boosters.length - 1))
    this.position = this.index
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

    this.canvas.tabIndex = openingMode ? -1 : 0
    if (openingMode) this.canvas.style.pointerEvents = "none"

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

    if (boosters[0]?.card_back) {
      this.cardBackTexture = loader.load(boosters[0].card_back, () => { this.dirty = true })
      this.cardBackTexture.colorSpace = THREE.SRGBColorSpace
      this.cardBackTexture.anisotropy = Math.min(8, this.renderer.capabilities.getMaxAnisotropy())
    }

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
      if (e.key === "Enter" || e.key === " ") {
        e.preventDefault()
        if (!e.repeat && !this.pointer && !this.transition && !this.focusTransition && !this.openingMode) this.onOpen(this.index)
        return
      }

      if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return

      e.preventDefault()

      this.move(e.key === "ArrowLeft" ? -1 : 1)
    }, options)

    this.resizeObserver = new ResizeObserver(
      () => this.resize()
    )

    this.resizeObserver.observe(host)

    this.resize()
    if (this.openingMode) this.addOpeningCards()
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
    if (this.focusTransition) return

    if (this.openingMode) {
      this.packs.forEach(({ slot }, i) => {
        slot.visible = i === this.index
        slot.position.set(0, i === this.index ? -(this.openingDrop || 0) : 0, 0)
        slot.rotation.set(0, 0, 0)
        slot.scale.setScalar(1.22)
      })

      this.dirty = true
      return
    }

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

  focusOpening() {
    if (this.focusTransition || this.disposed) return Promise.resolve()

    const entries = this.packs.map(({ slot }) => ({
      position: slot.position.clone(),
      rotation: slot.rotation.y,
      scale: slot.scale.x
    }))

    this.canvas.style.pointerEvents = "none"
    this.canvas.tabIndex = -1

    const selected = this.packs[this.index]
    selected.returning = null
    selected.x = selected.y = 0

    return new Promise(resolve => {
      this.focusTransition = { entries, start: performance.now(), resolve }
    })
  }

  addOpeningCards() {
    if (this.openingCards) return

    const material = new THREE.MeshBasicMaterial({ map: this.cardBackTexture, color: this.cardBackTexture ? 0xffffff : 0x101b2f, transparent: true, alphaTest: .1, side: THREE.DoubleSide, toneMapped: false })
    const geometry = new THREE.PlaneGeometry(CARD_WIDTH, CARD_HEIGHT)
    const group = new THREE.Group()

    for (let i = 0; i < 5; i++) {
      const card = new THREE.Mesh(geometry, material)
      card.position.set(0, .41, -.019 + i * .003)
      card.userData.startY = card.position.y
      group.add(card)
    }

    this.openingCards = group
    this.openingCardMeshes = [...group.children].reverse()
    this.openingCardAssets = { material, geometry }
    this.packs[this.index].pack.add(group)
  }

  openingCardRect(index) {
    const card = this.openingCardMeshes[index]
    this.scene.updateMatrixWorld(true)
    this.camera.updateMatrixWorld(true)
    const canvas = this.canvas.getBoundingClientRect()
    const points = []

    for (const x of [-CARD_WIDTH / 2, CARD_WIDTH / 2]) {
      for (const y of [-CARD_HEIGHT / 2, CARD_HEIGHT / 2]) {
        const p = new THREE.Vector3(x, y, 0).applyMatrix4(card.matrixWorld).project(this.camera)
        points.push([canvas.left + (p.x + 1) * canvas.width / 2, canvas.top + (1 - p.y) * canvas.height / 2])
      }
    }

    const left = Math.min(...points.map(p => p[0]))
    const top = Math.min(...points.map(p => p[1]))
    return { left, top, width: Math.max(...points.map(p => p[0])) - left, height: Math.max(...points.map(p => p[1])) - top }
  }

  lowerOpeningPack(progress) {
    this.openingDrop = 1.18 * ease(progress)
    this.packs[this.index].slot.position.y = -this.openingDrop
    this.dirty = true
  }

  liftOpeningCard(index, progress) {
    const card = this.openingCardMeshes[index]
    card.position.y = card.userData.startY + 2.06 * ease(progress)
    this.dirty = true
  }

  hideOpeningCard(index) {
    this.openingCardMeshes[index].visible = false
    this.dirty = true
  }

  openingHandleRect() {
    this.scene.updateMatrixWorld(true)
    this.camera.updateMatrixWorld(true)

    const bounds = new THREE.Box3().setFromObject(this.packs[this.index].pack.children[1])
    const points = []

    for (const x of [bounds.min.x, bounds.max.x]) {
      for (const y of [bounds.min.y, bounds.max.y]) {
        for (const z of [bounds.min.z, bounds.max.z]) {
          const p = new THREE.Vector3(x, y, z).project(this.camera)
          points.push([(p.x + 1) * this.host.clientWidth / 2, (1 - p.y) * this.host.clientHeight / 2])
        }
      }
    }

    const left = Math.min(...points.map(p => p[0]))
    const top = Math.min(...points.map(p => p[1]))
    return { left, top, width: Math.max(...points.map(p => p[0])) - left, height: Math.max(...points.map(p => p[1])) - top }
  }

  tearTop(progress, direction = 1) {
    const top = this.packs[this.index].pack.children[1]

    if (!this.tearParts) {
      const loose = top.clone(true)
      top.parent.add(loose)
      const heldPlane = new THREE.Plane()
      const loosePlane = new THREE.Plane()
      const materials = []

      for (const [group, plane] of [[top, heldPlane], [loose, loosePlane]]) {
        group.traverse(mesh => {
          if (!mesh.isMesh) return
          mesh.material = mesh.material.clone()
          mesh.material.clippingPlanes = [plane]
          mesh.material.needsUpdate = true
          materials.push(mesh.material)
        })
      }

      this.renderer.localClippingEnabled = true
      this.tearParts = { loose, heldPlane, loosePlane, materials }
    }

    const { loose, heldPlane, loosePlane } = this.tearParts
    const edge = 1.03
    const cutProgress = Math.min(progress / .9, 1)
    const cut = direction * (-edge + 2 * edge * cutProgress)
    const pivot = new THREE.Vector3(cut, (0.87 - .5) * 3.35, 0)
    const angle = -direction * .32 * Math.sin(cutProgress * Math.PI / 2)
    const release = THREE.MathUtils.smoothstep(progress, .9, 1)

    // The remaining foil stays fixed; only the already separated piece pivots.
    loose.rotation.z = angle
    loose.position.copy(pivot).sub(pivot.clone().applyAxisAngle(new THREE.Vector3(0, 0, 1), angle))
    loose.position.x += direction * release * .85
    loose.position.y += release * .95
    loose.position.z = release * .18

    this.scene.updateMatrixWorld(true)
    heldPlane.set(new THREE.Vector3(direction, 0, 0), -direction * cut).applyMatrix4(top.matrixWorld)
    loosePlane.set(new THREE.Vector3(-direction, 0, 0), direction * cut).applyMatrix4(loose.matrixWorld)

    top.visible = cutProgress < 1
    loose.visible = progress > 0 && progress < 1
    this.dirty = true
  }

  notifySelection() {
    this.canvas.setAttribute(
      "aria-label",
      `${this.boosters[this.index].name} booster. Click or press Enter to open. Drag to rotate or use arrow keys to change collection.`
    )

    this.onSelect(this.index)
  }

  move(direction) {
    if (this.pointer || this.transition || this.focusTransition || this.openingMode) return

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
      this.focusTransition ||
      this.openingMode ||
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
      startY: event.clientY,
      moved: false,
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

    if (!p.moved && Math.hypot(event.clientX - p.startX, event.clientY - p.startY) <= 6) return
    p.moved = true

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

      if (!cancelled && !p.moved && Math.hypot(event.clientX - p.startX, event.clientY - p.startY) <= 6 && this.hitIndex(event) === this.index) this.onOpen(this.index)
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

    if (this.focusTransition) {
      const focus = this.focusTransition
      const t = clamp((now - focus.start) / (this.reducedMotion ? 120 : 650), 0, 1)
      const eased = ease(t)

      this.packs.forEach(({ slot }, i) => {
        const from = focus.entries[i]
        if (i === this.index) {
          slot.position.copy(from.position).multiplyScalar(1 - eased)
          slot.rotation.y = lerp(from.rotation, 0, eased)
          slot.scale.setScalar(lerp(from.scale, 1.22, eased))
        } else {
          const direction = Math.sign(from.position.x) || (i < this.index ? -1 : 1)
          slot.position.set(from.position.x + direction * 8 * eased, from.position.y, from.position.z - 3 * eased)
          slot.scale.setScalar(lerp(from.scale, .65, eased))
        }
      })

      this.dirty = true

      if (t === 1) {
        this.focusTransition = null
        this.openingMode = true
        this.packs[this.index].pack.rotation.set(0, 0, 0)
        this.addOpeningCards()
        this.updateLayout()
        focus.resolve()
      }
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
    this.cardBackTexture?.dispose()

    this.tearParts?.materials.forEach(material => material.dispose())
    if (this.openingCardAssets) Object.values(this.openingCardAssets).forEach(asset => asset.dispose())
    this.focusTransition?.resolve()
    this.model.dispose()
    this.environment.dispose()
    this.renderer.dispose()

    this.canvas.remove()
  }
}