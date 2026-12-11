var __defProp = Object.defineProperty;
var __getOwnPropDesc = Object.getOwnPropertyDescriptor;
var __getOwnPropNames = Object.getOwnPropertyNames;
var __hasOwnProp = Object.prototype.hasOwnProperty;
var __export = (target, all) => {
  for (var name in all)
    __defProp(target, name, { get: all[name], enumerable: true });
};
var __copyProps = (to, from, except, desc) => {
  if (from && typeof from === "object" || typeof from === "function") {
    for (let key of __getOwnPropNames(from))
      if (!__hasOwnProp.call(to, key) && key !== except)
        __defProp(to, key, { get: () => from[key], enumerable: !(desc = __getOwnPropDesc(from, key)) || desc.enumerable });
  }
  return to;
};
var __toCommonJS = (mod) => __copyProps(__defProp({}, "__esModule", { value: true }), mod);

// js/backpex.js
var backpex_exports = {};
__export(backpex_exports, {
  BackpexPreferences: () => BackpexPreferences,
  Hooks: () => hooks_exports,
  backpexParams: () => backpexParams
});
module.exports = __toCommonJS(backpex_exports);

// js/hooks/index.js
var hooks_exports = {};
__export(hooks_exports, {
  BackpexCancelEntry: () => cancel_entry_default,
  BackpexCombobox: () => combobox_default,
  BackpexCurrencyInput: () => currency_input_default,
  BackpexDragHover: () => drag_hover_default,
  BackpexDropdown: () => dropdown_default,
  BackpexPreferences: () => BackpexPreferences,
  BackpexPreferencesHook: () => preferences_default,
  BackpexSidebar: () => sidebar_default,
  BackpexSidebarSections: () => sidebar_sections_default,
  BackpexStickyActions: () => sticky_actions_default,
  BackpexThemeSelector: () => theme_selector_default,
  BackpexTooltip: () => tooltip_default
});

// js/hooks/_cancel_entry.js
var cancel_entry_default = {
  mounted() {
    this.form = this.el.closest("form");
    const uploadKey = this.el.dataset.uploadKey;
    this.handleEvent(`cancel-entry:${uploadKey}`, (e) => {
      this.dispatchChangeEvent();
    });
    this.handleEvent(`cancel-existing-entry:${uploadKey}`, (e) => {
      this.dispatchChangeEvent();
    });
  },
  dispatchChangeEvent() {
    if (this.form) {
      this.el.dispatchEvent(new Event("input", { bubbles: true }));
    }
  }
};

// ../node_modules/@floating-ui/utils/dist/floating-ui.utils.mjs
var min = Math.min;
var max = Math.max;
var round = Math.round;
var floor = Math.floor;
var createCoords = (v) => ({
  x: v,
  y: v
});
var oppositeSideMap = {
  left: "right",
  right: "left",
  bottom: "top",
  top: "bottom"
};
function clamp(start, value, end) {
  return max(start, min(value, end));
}
function evaluate(value, param) {
  return typeof value === "function" ? value(param) : value;
}
function getSide(placement) {
  return placement.split("-")[0];
}
function getAlignment(placement) {
  return placement.split("-")[1];
}
function getOppositeAxis(axis) {
  return axis === "x" ? "y" : "x";
}
function getAxisLength(axis) {
  return axis === "y" ? "height" : "width";
}
function getSideAxis(placement) {
  const firstChar = placement[0];
  return firstChar === "t" || firstChar === "b" ? "y" : "x";
}
function getAlignmentAxis(placement) {
  return getOppositeAxis(getSideAxis(placement));
}
function getAlignmentSides(placement, rects, rtl) {
  if (rtl === void 0) {
    rtl = false;
  }
  const alignment = getAlignment(placement);
  const alignmentAxis = getAlignmentAxis(placement);
  const length = getAxisLength(alignmentAxis);
  let mainAlignmentSide = alignmentAxis === "x" ? alignment === (rtl ? "end" : "start") ? "right" : "left" : alignment === "start" ? "bottom" : "top";
  if (rects.reference[length] > rects.floating[length]) {
    mainAlignmentSide = getOppositePlacement(mainAlignmentSide);
  }
  return [mainAlignmentSide, getOppositePlacement(mainAlignmentSide)];
}
function getExpandedPlacements(placement) {
  const oppositePlacement = getOppositePlacement(placement);
  return [getOppositeAlignmentPlacement(placement), oppositePlacement, getOppositeAlignmentPlacement(oppositePlacement)];
}
function getOppositeAlignmentPlacement(placement) {
  return placement.includes("start") ? placement.replace("start", "end") : placement.replace("end", "start");
}
var lrPlacement = ["left", "right"];
var rlPlacement = ["right", "left"];
var tbPlacement = ["top", "bottom"];
var btPlacement = ["bottom", "top"];
function getSideList(side, isStart, rtl) {
  switch (side) {
    case "top":
    case "bottom":
      if (rtl) return isStart ? rlPlacement : lrPlacement;
      return isStart ? lrPlacement : rlPlacement;
    case "left":
    case "right":
      return isStart ? tbPlacement : btPlacement;
    default:
      return [];
  }
}
function getOppositeAxisPlacements(placement, flipAlignment, direction, rtl) {
  const alignment = getAlignment(placement);
  let list = getSideList(getSide(placement), direction === "start", rtl);
  if (alignment) {
    list = list.map((side) => side + "-" + alignment);
    if (flipAlignment) {
      list = list.concat(list.map(getOppositeAlignmentPlacement));
    }
  }
  return list;
}
function getOppositePlacement(placement) {
  const side = getSide(placement);
  return oppositeSideMap[side] + placement.slice(side.length);
}
function expandPaddingObject(padding) {
  var _padding$top, _padding$right, _padding$bottom, _padding$left;
  return {
    top: (_padding$top = padding.top) != null ? _padding$top : 0,
    right: (_padding$right = padding.right) != null ? _padding$right : 0,
    bottom: (_padding$bottom = padding.bottom) != null ? _padding$bottom : 0,
    left: (_padding$left = padding.left) != null ? _padding$left : 0
  };
}
function getPaddingObject(padding) {
  return typeof padding !== "number" ? expandPaddingObject(padding) : {
    top: padding,
    right: padding,
    bottom: padding,
    left: padding
  };
}
function rectToClientRect(rect) {
  const {
    x,
    y,
    width,
    height
  } = rect;
  return {
    width,
    height,
    top: y,
    left: x,
    right: x + width,
    bottom: y + height,
    x,
    y
  };
}

// ../node_modules/@floating-ui/core/dist/floating-ui.core.mjs
function computeCoordsFromPlacement(_ref, placement, rtl) {
  let {
    reference,
    floating
  } = _ref;
  const sideAxis = getSideAxis(placement);
  const alignmentAxis = getAlignmentAxis(placement);
  const alignLength = getAxisLength(alignmentAxis);
  const side = getSide(placement);
  const isVertical = sideAxis === "y";
  const commonX = reference.x + reference.width / 2 - floating.width / 2;
  const commonY = reference.y + reference.height / 2 - floating.height / 2;
  const commonAlign = reference[alignLength] / 2 - floating[alignLength] / 2;
  let coords;
  switch (side) {
    case "top":
      coords = {
        x: commonX,
        y: reference.y - floating.height
      };
      break;
    case "bottom":
      coords = {
        x: commonX,
        y: reference.y + reference.height
      };
      break;
    case "right":
      coords = {
        x: reference.x + reference.width,
        y: commonY
      };
      break;
    case "left":
      coords = {
        x: reference.x - floating.width,
        y: commonY
      };
      break;
    default:
      coords = {
        x: reference.x,
        y: reference.y
      };
  }
  const alignment = getAlignment(placement);
  if (alignment) {
    coords[alignmentAxis] += commonAlign * (alignment === "end" ? 1 : -1) * (rtl && isVertical ? -1 : 1);
  }
  return coords;
}
async function detectOverflow(state, options) {
  var _await$platform$isEle;
  if (options === void 0) {
    options = {};
  }
  const {
    x,
    y,
    platform: platform2,
    rects,
    elements,
    strategy
  } = state;
  const {
    boundary = "clippingAncestors",
    rootBoundary = "viewport",
    elementContext = "floating",
    altBoundary = false,
    padding = 0
  } = evaluate(options, state);
  const paddingObject = getPaddingObject(padding);
  const altContext = elementContext === "floating" ? "reference" : "floating";
  const element = elements[altBoundary ? altContext : elementContext];
  const clippingClientRect = rectToClientRect(await platform2.getClippingRect({
    element: ((_await$platform$isEle = await (platform2.isElement == null ? void 0 : platform2.isElement(element))) != null ? _await$platform$isEle : true) ? element : element.contextElement || await (platform2.getDocumentElement == null ? void 0 : platform2.getDocumentElement(elements.floating)),
    boundary,
    rootBoundary,
    strategy
  }));
  const rect = elementContext === "floating" ? {
    x,
    y,
    width: rects.floating.width,
    height: rects.floating.height
  } : rects.reference;
  const offsetParent = await (platform2.getOffsetParent == null ? void 0 : platform2.getOffsetParent(elements.floating));
  const offsetScale = await (platform2.isElement == null ? void 0 : platform2.isElement(offsetParent)) && await (platform2.getScale == null ? void 0 : platform2.getScale(offsetParent)) || {
    x: 1,
    y: 1
  };
  const elementClientRect = rectToClientRect(platform2.convertOffsetParentRelativeRectToViewportRelativeRect ? await platform2.convertOffsetParentRelativeRectToViewportRelativeRect({
    elements,
    rect,
    offsetParent,
    strategy
  }) : rect);
  return {
    top: (clippingClientRect.top - elementClientRect.top + paddingObject.top) / offsetScale.y,
    bottom: (elementClientRect.bottom - clippingClientRect.bottom + paddingObject.bottom) / offsetScale.y,
    left: (clippingClientRect.left - elementClientRect.left + paddingObject.left) / offsetScale.x,
    right: (elementClientRect.right - clippingClientRect.right + paddingObject.right) / offsetScale.x
  };
}
var MAX_RESET_COUNT = 50;
var computePosition = async (reference, floating, config) => {
  const {
    placement = "bottom",
    strategy = "absolute",
    middleware = [],
    platform: platform2
  } = config;
  const platformWithDetectOverflow = platform2.detectOverflow ? platform2 : {
    ...platform2,
    detectOverflow
  };
  const rtl = await (platform2.isRTL == null ? void 0 : platform2.isRTL(floating));
  let rects = await platform2.getElementRects({
    reference,
    floating,
    strategy
  });
  let {
    x,
    y
  } = computeCoordsFromPlacement(rects, placement, rtl);
  let statefulPlacement = placement;
  let resetCount = 0;
  const middlewareData = {};
  for (let i = 0; i < middleware.length; i++) {
    const currentMiddleware = middleware[i];
    if (!currentMiddleware) {
      continue;
    }
    const {
      name,
      fn
    } = currentMiddleware;
    const {
      x: nextX,
      y: nextY,
      data,
      reset
    } = await fn({
      x,
      y,
      initialPlacement: placement,
      placement: statefulPlacement,
      strategy,
      middlewareData,
      rects,
      platform: platformWithDetectOverflow,
      elements: {
        reference,
        floating
      }
    });
    x = nextX != null ? nextX : x;
    y = nextY != null ? nextY : y;
    middlewareData[name] = {
      ...middlewareData[name],
      ...data
    };
    if (reset && resetCount < MAX_RESET_COUNT) {
      resetCount++;
      if (typeof reset === "object") {
        if (reset.placement) {
          statefulPlacement = reset.placement;
        }
        if (reset.rects) {
          rects = reset.rects === true ? await platform2.getElementRects({
            reference,
            floating,
            strategy
          }) : reset.rects;
        }
        ({
          x,
          y
        } = computeCoordsFromPlacement(rects, statefulPlacement, rtl));
      }
      i = -1;
    }
  }
  return {
    x,
    y,
    placement: statefulPlacement,
    strategy,
    middlewareData
  };
};
var flip = function(options) {
  if (options === void 0) {
    options = {};
  }
  return {
    name: "flip",
    options,
    async fn(state) {
      var _middlewareData$arrow, _middlewareData$flip;
      const {
        placement,
        middlewareData,
        rects,
        initialPlacement,
        platform: platform2,
        elements
      } = state;
      const {
        mainAxis: checkMainAxis = true,
        crossAxis: checkCrossAxis = true,
        fallbackPlacements: specifiedFallbackPlacements,
        fallbackStrategy = "bestFit",
        fallbackAxisSideDirection = "none",
        flipAlignment = true,
        ...detectOverflowOptions
      } = evaluate(options, state);
      if ((_middlewareData$arrow = middlewareData.arrow) != null && _middlewareData$arrow.alignmentOffset) {
        return {};
      }
      const side = getSide(placement);
      const initialSideAxis = getSideAxis(initialPlacement);
      const isBasePlacement = getSide(initialPlacement) === initialPlacement;
      const rtl = await (platform2.isRTL == null ? void 0 : platform2.isRTL(elements.floating));
      const fallbackPlacements = specifiedFallbackPlacements || (isBasePlacement || !flipAlignment ? [getOppositePlacement(initialPlacement)] : getExpandedPlacements(initialPlacement));
      const hasFallbackAxisSideDirection = fallbackAxisSideDirection !== "none";
      if (!specifiedFallbackPlacements && hasFallbackAxisSideDirection) {
        fallbackPlacements.push(...getOppositeAxisPlacements(initialPlacement, flipAlignment, fallbackAxisSideDirection, rtl));
      }
      const placements2 = [initialPlacement, ...fallbackPlacements];
      const overflow = await platform2.detectOverflow(state, detectOverflowOptions);
      const overflows = [];
      let overflowsData = ((_middlewareData$flip = middlewareData.flip) == null ? void 0 : _middlewareData$flip.overflows) || [];
      if (checkMainAxis) {
        overflows.push(overflow[side]);
      }
      if (checkCrossAxis) {
        const sides2 = getAlignmentSides(placement, rects, rtl);
        overflows.push(overflow[sides2[0]], overflow[sides2[1]]);
      }
      overflowsData = [...overflowsData, {
        placement,
        overflows
      }];
      if (!overflows.every((side2) => side2 <= 0)) {
        var _middlewareData$flip2, _overflowsData$filter;
        const nextIndex = (((_middlewareData$flip2 = middlewareData.flip) == null ? void 0 : _middlewareData$flip2.index) || 0) + 1;
        const nextPlacement = placements2[nextIndex];
        if (nextPlacement) {
          const ignoreCrossAxisOverflow = checkCrossAxis === "alignment" ? initialSideAxis !== getSideAxis(nextPlacement) : false;
          if (!ignoreCrossAxisOverflow || // We leave the current main axis only if every placement on that axis
          // overflows the main axis.
          overflowsData.every((d) => getSideAxis(d.placement) === initialSideAxis ? d.overflows[0] > 0 : true)) {
            return {
              data: {
                index: nextIndex,
                overflows: overflowsData
              },
              reset: {
                placement: nextPlacement
              }
            };
          }
        }
        let resetPlacement = (_overflowsData$filter = overflowsData.filter((d) => d.overflows[0] <= 0).sort((a, b) => a.overflows[1] - b.overflows[1])[0]) == null ? void 0 : _overflowsData$filter.placement;
        if (!resetPlacement) {
          switch (fallbackStrategy) {
            case "bestFit": {
              var _overflowsData$filter2;
              const placement2 = (_overflowsData$filter2 = overflowsData.filter((d) => {
                if (hasFallbackAxisSideDirection) {
                  const currentSideAxis = getSideAxis(d.placement);
                  return currentSideAxis === initialSideAxis || // Create a bias to the `y` side axis due to horizontal
                  // reading directions favoring greater width.
                  currentSideAxis === "y";
                }
                return true;
              }).map((d) => [d.placement, d.overflows.filter((overflow2) => overflow2 > 0).reduce((acc, overflow2) => acc + overflow2, 0)]).sort((a, b) => a[1] - b[1])[0]) == null ? void 0 : _overflowsData$filter2[0];
              if (placement2) {
                resetPlacement = placement2;
              }
              break;
            }
            case "initialPlacement":
              resetPlacement = initialPlacement;
              break;
          }
        }
        if (placement !== resetPlacement) {
          return {
            reset: {
              placement: resetPlacement
            }
          };
        }
      }
      return {};
    }
  };
};
var originSides = /* @__PURE__ */ new Set(["left", "top"]);
async function convertValueToCoords(state, options) {
  const {
    placement,
    platform: platform2,
    elements
  } = state;
  const rtl = await (platform2.isRTL == null ? void 0 : platform2.isRTL(elements.floating));
  const side = getSide(placement);
  const alignment = getAlignment(placement);
  const isVertical = getSideAxis(placement) === "y";
  const mainAxisMulti = originSides.has(side) ? -1 : 1;
  const crossAxisMulti = rtl && isVertical ? -1 : 1;
  const rawValue = evaluate(options, state);
  let {
    mainAxis,
    crossAxis,
    alignmentAxis
  } = typeof rawValue === "number" ? {
    mainAxis: rawValue,
    crossAxis: 0,
    alignmentAxis: null
  } : {
    mainAxis: rawValue.mainAxis || 0,
    crossAxis: rawValue.crossAxis || 0,
    alignmentAxis: rawValue.alignmentAxis
  };
  if (alignment && typeof alignmentAxis === "number") {
    crossAxis = alignment === "end" ? alignmentAxis * -1 : alignmentAxis;
  }
  return isVertical ? {
    x: crossAxis * crossAxisMulti,
    y: mainAxis * mainAxisMulti
  } : {
    x: mainAxis * mainAxisMulti,
    y: crossAxis * crossAxisMulti
  };
}
var offset = function(options) {
  if (options === void 0) {
    options = 0;
  }
  return {
    name: "offset",
    options,
    async fn(state) {
      var _middlewareData$offse, _middlewareData$arrow;
      const {
        x,
        y,
        placement,
        middlewareData
      } = state;
      const diffCoords = await convertValueToCoords(state, options);
      if (placement === ((_middlewareData$offse = middlewareData.offset) == null ? void 0 : _middlewareData$offse.placement) && (_middlewareData$arrow = middlewareData.arrow) != null && _middlewareData$arrow.alignmentOffset) {
        return {};
      }
      return {
        x: x + diffCoords.x,
        y: y + diffCoords.y,
        data: {
          ...diffCoords,
          placement
        }
      };
    }
  };
};
var shift = function(options) {
  if (options === void 0) {
    options = {};
  }
  return {
    name: "shift",
    options,
    async fn(state) {
      const {
        x,
        y,
        placement,
        platform: platform2
      } = state;
      const {
        mainAxis: checkMainAxis = true,
        crossAxis: checkCrossAxis = false,
        limiter = {
          fn: (_ref) => {
            let {
              x: x2,
              y: y2
            } = _ref;
            return {
              x: x2,
              y: y2
            };
          }
        },
        ...detectOverflowOptions
      } = evaluate(options, state);
      const coords = {
        x,
        y
      };
      const overflow = await platform2.detectOverflow(state, detectOverflowOptions);
      const crossAxis = getSideAxis(placement);
      const mainAxis = getOppositeAxis(crossAxis);
      let mainAxisCoord = coords[mainAxis];
      let crossAxisCoord = coords[crossAxis];
      const clampCoord = (axis, coord) => clamp(coord + overflow[axis === "y" ? "top" : "left"], coord, coord - overflow[axis === "y" ? "bottom" : "right"]);
      if (checkMainAxis) {
        mainAxisCoord = clampCoord(mainAxis, mainAxisCoord);
      }
      if (checkCrossAxis) {
        crossAxisCoord = clampCoord(crossAxis, crossAxisCoord);
      }
      const limitedCoords = limiter.fn({
        ...state,
        [mainAxis]: mainAxisCoord,
        [crossAxis]: crossAxisCoord
      });
      return {
        ...limitedCoords,
        data: {
          x: limitedCoords.x - x,
          y: limitedCoords.y - y,
          enabled: {
            [mainAxis]: checkMainAxis,
            [crossAxis]: checkCrossAxis
          }
        }
      };
    }
  };
};
var size = function(options) {
  if (options === void 0) {
    options = {};
  }
  return {
    name: "size",
    options,
    async fn(state) {
      const {
        placement,
        rects,
        platform: platform2,
        elements
      } = state;
      const {
        apply = () => {
        },
        ...detectOverflowOptions
      } = evaluate(options, state);
      const overflow = await platform2.detectOverflow(state, detectOverflowOptions);
      const side = getSide(placement);
      const alignment = getAlignment(placement);
      const isYAxis = getSideAxis(placement) === "y";
      const {
        width,
        height
      } = rects.floating;
      let heightSide;
      let widthSide;
      if (side === "top" || side === "bottom") {
        heightSide = side;
        widthSide = alignment === (await (platform2.isRTL == null ? void 0 : platform2.isRTL(elements.floating)) ? "start" : "end") ? "left" : "right";
      } else {
        widthSide = side;
        heightSide = alignment === "end" ? "top" : "bottom";
      }
      const maximumClippingHeight = height - overflow.top - overflow.bottom;
      const maximumClippingWidth = width - overflow.left - overflow.right;
      const overflowAvailableHeight = min(height - overflow[heightSide], maximumClippingHeight);
      const overflowAvailableWidth = min(width - overflow[widthSide], maximumClippingWidth);
      const shiftData = state.middlewareData.shift;
      const noShift = !shiftData;
      let availableHeight = overflowAvailableHeight;
      let availableWidth = overflowAvailableWidth;
      if (shiftData != null && shiftData.enabled.x) {
        availableWidth = maximumClippingWidth;
      }
      if (shiftData != null && shiftData.enabled.y) {
        availableHeight = maximumClippingHeight;
      }
      if (noShift && !alignment) {
        if (isYAxis) {
          availableWidth = width - 2 * max(overflow.left, overflow.right);
        } else {
          availableHeight = height - 2 * max(overflow.top, overflow.bottom);
        }
      }
      await apply({
        ...state,
        availableWidth,
        availableHeight
      });
      const nextDimensions = await platform2.getDimensions(elements.floating);
      if (width !== nextDimensions.width || height !== nextDimensions.height) {
        return {
          reset: {
            rects: true
          }
        };
      }
      return {};
    }
  };
};

// ../node_modules/@floating-ui/utils/dist/floating-ui.utils.dom.mjs
function hasWindow() {
  return typeof window !== "undefined";
}
function getNodeName(node) {
  if (isNode(node)) {
    return (node.nodeName || "").toLowerCase();
  }
  return "#document";
}
function getWindow(node) {
  var _node$ownerDocument;
  return (node == null || (_node$ownerDocument = node.ownerDocument) == null ? void 0 : _node$ownerDocument.defaultView) || window;
}
function getDocumentElement(node) {
  var _ref;
  return (_ref = (isNode(node) ? node.ownerDocument : node.document) || window.document) == null ? void 0 : _ref.documentElement;
}
function isNode(value) {
  if (!hasWindow()) {
    return false;
  }
  return value instanceof Node || value instanceof getWindow(value).Node;
}
function isElement(value) {
  if (!hasWindow()) {
    return false;
  }
  return value instanceof Element || value instanceof getWindow(value).Element;
}
function isHTMLElement(value) {
  if (!hasWindow()) {
    return false;
  }
  return value instanceof HTMLElement || value instanceof getWindow(value).HTMLElement;
}
function isShadowRoot(value) {
  if (!hasWindow() || typeof ShadowRoot === "undefined") {
    return false;
  }
  return value instanceof ShadowRoot || value instanceof getWindow(value).ShadowRoot;
}
function isOverflowElement(element) {
  const {
    overflow,
    overflowX,
    overflowY,
    display
  } = getComputedStyle2(element);
  return /auto|scroll|overlay|hidden|clip/.test(overflow + overflowY + overflowX) && display !== "inline" && display !== "contents";
}
function isTableElement(element) {
  return /^(table|td|th)$/.test(getNodeName(element));
}
function isTopLayer(element) {
  try {
    if (element.matches(":popover-open")) {
      return true;
    }
  } catch (_e) {
  }
  try {
    return element.matches(":modal");
  } catch (_e) {
    return false;
  }
}
var willChangeRe = /transform|translate|scale|rotate|perspective|filter/;
var containRe = /paint|layout|strict|content/;
var isNotNone = (value) => !!value && value !== "none";
var isWebKitValue;
function isContainingBlock(elementOrCss) {
  const css = isElement(elementOrCss) ? getComputedStyle2(elementOrCss) : elementOrCss;
  return isNotNone(css.transform) || isNotNone(css.translate) || isNotNone(css.scale) || isNotNone(css.rotate) || isNotNone(css.perspective) || !isWebKit() && (isNotNone(css.backdropFilter) || isNotNone(css.filter)) || willChangeRe.test(css.willChange || "") || containRe.test(css.contain || "");
}
function getContainingBlock(element) {
  let currentNode = getParentNode(element);
  while (isHTMLElement(currentNode) && !isLastTraversableNode(currentNode)) {
    if (isContainingBlock(currentNode)) {
      return currentNode;
    } else if (isTopLayer(currentNode)) {
      return null;
    }
    currentNode = getParentNode(currentNode);
  }
  return null;
}
function isWebKit() {
  if (isWebKitValue == null) {
    isWebKitValue = typeof CSS !== "undefined" && CSS.supports && CSS.supports("-webkit-backdrop-filter", "none");
  }
  return isWebKitValue;
}
function isLastTraversableNode(node) {
  return /^(html|body|#document)$/.test(getNodeName(node));
}
function getComputedStyle2(element) {
  return getWindow(element).getComputedStyle(element);
}
function getNodeScroll(element) {
  if (isElement(element)) {
    return {
      scrollLeft: element.scrollLeft,
      scrollTop: element.scrollTop
    };
  }
  return {
    scrollLeft: element.scrollX,
    scrollTop: element.scrollY
  };
}
function getParentNode(node) {
  if (getNodeName(node) === "html") {
    return node;
  }
  const result = (
    // Step into the shadow DOM of the parent of a slotted node.
    node.assignedSlot || // DOM Element detected.
    node.parentNode || // ShadowRoot detected.
    isShadowRoot(node) && node.host || // Fallback.
    getDocumentElement(node)
  );
  return isShadowRoot(result) ? result.host : result;
}
function getNearestOverflowAncestor(node) {
  const parentNode = getParentNode(node);
  if (isLastTraversableNode(parentNode)) {
    return (node.ownerDocument || node).body;
  }
  if (isHTMLElement(parentNode) && isOverflowElement(parentNode)) {
    return parentNode;
  }
  return getNearestOverflowAncestor(parentNode);
}
function getOverflowAncestors(node, list, traverseIframes) {
  var _node$ownerDocument2;
  if (list === void 0) {
    list = [];
  }
  if (traverseIframes === void 0) {
    traverseIframes = true;
  }
  const scrollableAncestor = getNearestOverflowAncestor(node);
  const isBody = scrollableAncestor === ((_node$ownerDocument2 = node.ownerDocument) == null ? void 0 : _node$ownerDocument2.body);
  const win = getWindow(scrollableAncestor);
  if (isBody) {
    const frameElement = getFrameElement(win);
    return list.concat(win, win.visualViewport || [], isOverflowElement(scrollableAncestor) ? scrollableAncestor : [], frameElement && traverseIframes ? getOverflowAncestors(frameElement) : []);
  } else {
    return list.concat(scrollableAncestor, getOverflowAncestors(scrollableAncestor, [], traverseIframes));
  }
}
function getFrameElement(win) {
  return win.parent && Object.getPrototypeOf(win.parent) ? win.frameElement : null;
}

// ../node_modules/@floating-ui/dom/dist/floating-ui.dom.mjs
function getCssDimensions(element) {
  const css = getComputedStyle2(element);
  let width = parseFloat(css.width) || 0;
  let height = parseFloat(css.height) || 0;
  const hasOffset = isHTMLElement(element);
  const offsetWidth = hasOffset ? element.offsetWidth : width;
  const offsetHeight = hasOffset ? element.offsetHeight : height;
  const shouldFallback = round(width) !== offsetWidth || round(height) !== offsetHeight;
  if (shouldFallback) {
    width = offsetWidth;
    height = offsetHeight;
  }
  return {
    width,
    height,
    $: shouldFallback
  };
}
function unwrapElement(element) {
  return !isElement(element) ? element.contextElement : element;
}
function getScale(element) {
  const domElement = unwrapElement(element);
  if (!isHTMLElement(domElement)) {
    return createCoords(1);
  }
  const rect = domElement.getBoundingClientRect();
  const {
    width,
    height,
    $
  } = getCssDimensions(domElement);
  let x = ($ ? round(rect.width) : rect.width) / width;
  let y = ($ ? round(rect.height) : rect.height) / height;
  if (!x || !Number.isFinite(x)) {
    x = 1;
  }
  if (!y || !Number.isFinite(y)) {
    y = 1;
  }
  return {
    x,
    y
  };
}
var noOffsets = /* @__PURE__ */ createCoords(0);
function getVisualOffsets(element) {
  const win = getWindow(element);
  if (!isWebKit() || !win.visualViewport) {
    return noOffsets;
  }
  return {
    x: win.visualViewport.offsetLeft,
    y: win.visualViewport.offsetTop
  };
}
function shouldAddVisualOffsets(element, isFixed, floatingOffsetParent) {
  if (isFixed === void 0) {
    isFixed = false;
  }
  return !!floatingOffsetParent && isFixed && floatingOffsetParent === getWindow(element);
}
function getBoundingClientRect(element, includeScale, isFixedStrategy, offsetParent) {
  if (includeScale === void 0) {
    includeScale = false;
  }
  if (isFixedStrategy === void 0) {
    isFixedStrategy = false;
  }
  const clientRect = element.getBoundingClientRect();
  const domElement = unwrapElement(element);
  let scale = createCoords(1);
  if (includeScale) {
    if (offsetParent) {
      if (isElement(offsetParent)) {
        scale = getScale(offsetParent);
      }
    } else {
      scale = getScale(element);
    }
  }
  const visualOffsets = shouldAddVisualOffsets(domElement, isFixedStrategy, offsetParent) ? getVisualOffsets(domElement) : createCoords(0);
  let x = (clientRect.left + visualOffsets.x) / scale.x;
  let y = (clientRect.top + visualOffsets.y) / scale.y;
  let width = clientRect.width / scale.x;
  let height = clientRect.height / scale.y;
  if (domElement && offsetParent) {
    const win = getWindow(domElement);
    const offsetWin = isElement(offsetParent) ? getWindow(offsetParent) : offsetParent;
    let currentWin = win;
    let currentIFrame = getFrameElement(currentWin);
    while (currentIFrame && offsetWin !== currentWin) {
      const iframeScale = getScale(currentIFrame);
      const iframeRect = currentIFrame.getBoundingClientRect();
      const css = getComputedStyle2(currentIFrame);
      const left = iframeRect.left + (currentIFrame.clientLeft + parseFloat(css.paddingLeft)) * iframeScale.x;
      const top = iframeRect.top + (currentIFrame.clientTop + parseFloat(css.paddingTop)) * iframeScale.y;
      x *= iframeScale.x;
      y *= iframeScale.y;
      width *= iframeScale.x;
      height *= iframeScale.y;
      x += left;
      y += top;
      currentWin = getWindow(currentIFrame);
      currentIFrame = getFrameElement(currentWin);
    }
  }
  return rectToClientRect({
    width,
    height,
    x,
    y
  });
}
function getWindowScrollBarX(element, rect) {
  const leftScroll = getNodeScroll(element).scrollLeft;
  if (!rect) {
    return getBoundingClientRect(getDocumentElement(element)).left + leftScroll;
  }
  return rect.left + leftScroll;
}
function getHTMLOffset(documentElement, scroll) {
  const htmlRect = documentElement.getBoundingClientRect();
  const x = htmlRect.left + scroll.scrollLeft - getWindowScrollBarX(documentElement, htmlRect);
  const y = htmlRect.top + scroll.scrollTop;
  return {
    x,
    y
  };
}
function convertOffsetParentRelativeRectToViewportRelativeRect(_ref) {
  let {
    elements,
    rect,
    offsetParent,
    strategy
  } = _ref;
  const isFixed = strategy === "fixed";
  const documentElement = getDocumentElement(offsetParent);
  const topLayer = elements ? isTopLayer(elements.floating) : false;
  if (offsetParent === documentElement || topLayer && isFixed) {
    return rect;
  }
  let scroll = {
    scrollLeft: 0,
    scrollTop: 0
  };
  let scale = createCoords(1);
  const offsets = createCoords(0);
  const isOffsetParentAnElement = isHTMLElement(offsetParent);
  if (isOffsetParentAnElement || !isFixed) {
    if (getNodeName(offsetParent) !== "body" || isOverflowElement(documentElement)) {
      scroll = getNodeScroll(offsetParent);
    }
    if (isOffsetParentAnElement) {
      const offsetRect = getBoundingClientRect(offsetParent);
      scale = getScale(offsetParent);
      offsets.x = offsetRect.x + offsetParent.clientLeft;
      offsets.y = offsetRect.y + offsetParent.clientTop;
    }
  }
  const htmlOffset = documentElement && !isOffsetParentAnElement && !isFixed ? getHTMLOffset(documentElement, scroll) : createCoords(0);
  return {
    width: rect.width * scale.x,
    height: rect.height * scale.y,
    x: rect.x * scale.x - scroll.scrollLeft * scale.x + offsets.x + htmlOffset.x,
    y: rect.y * scale.y - scroll.scrollTop * scale.y + offsets.y + htmlOffset.y
  };
}
function getClientRects(element) {
  return element.getClientRects ? Array.from(element.getClientRects()) : [];
}
function getDocumentRect(html) {
  const scroll = getNodeScroll(html);
  const body = html.ownerDocument.body;
  const width = max(html.scrollWidth, html.clientWidth, body.scrollWidth, body.clientWidth);
  const height = max(html.scrollHeight, html.clientHeight, body.scrollHeight, body.clientHeight);
  let x = -scroll.scrollLeft + getWindowScrollBarX(html);
  const y = -scroll.scrollTop;
  if (getComputedStyle2(body).direction === "rtl") {
    x += max(html.clientWidth, body.clientWidth) - width;
  }
  return {
    width,
    height,
    x,
    y
  };
}
var SCROLLBAR_MAX = 25;
function getViewportRect(element, strategy, rootBoundary) {
  if (rootBoundary === void 0) {
    rootBoundary = "viewport";
  }
  const isLayoutViewport = rootBoundary === "layoutViewport";
  const win = getWindow(element);
  const html = getDocumentElement(element);
  const visualViewport = win.visualViewport;
  let width = html.clientWidth;
  let height = html.clientHeight;
  let x = 0;
  let y = 0;
  if (visualViewport) {
    const layoutRelativeClientCoords = !isWebKit() || strategy === "fixed";
    if (isLayoutViewport) {
      if (!layoutRelativeClientCoords) {
        x = -visualViewport.offsetLeft;
        y = -visualViewport.offsetTop;
      }
    } else {
      width = visualViewport.width;
      height = visualViewport.height;
      if (layoutRelativeClientCoords) {
        x = visualViewport.offsetLeft;
        y = visualViewport.offsetTop;
      }
    }
  }
  const windowScrollbarX = getWindowScrollBarX(html);
  if (windowScrollbarX <= 0) {
    const doc = html.ownerDocument;
    const body = doc.body;
    const bodyStyles = getComputedStyle(body);
    const bodyMarginInline = doc.compatMode === "CSS1Compat" ? parseFloat(bodyStyles.marginLeft) + parseFloat(bodyStyles.marginRight) || 0 : 0;
    const reservedWidth = Math.abs(html.clientWidth - body.clientWidth - bodyMarginInline);
    const gutter = getComputedStyle(html).scrollbarGutter === "stable both-edges" ? reservedWidth / 2 : reservedWidth;
    if (gutter <= SCROLLBAR_MAX) {
      width -= gutter;
    }
  }
  return {
    width,
    height,
    x,
    y
  };
}
function getInnerBoundingClientRect(element, strategy) {
  const clientRect = getBoundingClientRect(element, true, strategy === "fixed");
  const top = clientRect.top + element.clientTop;
  const left = clientRect.left + element.clientLeft;
  const scale = getScale(element);
  const width = element.clientWidth * scale.x;
  const height = element.clientHeight * scale.y;
  const x = left * scale.x;
  const y = top * scale.y;
  return {
    width,
    height,
    x,
    y
  };
}
function getClientRectFromClippingAncestor(element, clippingAncestor, strategy) {
  let rect;
  if (clippingAncestor === "viewport" || clippingAncestor === "layoutViewport") {
    rect = getViewportRect(element, strategy, clippingAncestor);
  } else if (clippingAncestor === "document") {
    rect = getDocumentRect(getDocumentElement(element));
  } else if (isElement(clippingAncestor)) {
    rect = getInnerBoundingClientRect(clippingAncestor, strategy);
  } else {
    const visualOffsets = getVisualOffsets(element);
    rect = {
      x: clippingAncestor.x - visualOffsets.x,
      y: clippingAncestor.y - visualOffsets.y,
      width: clippingAncestor.width,
      height: clippingAncestor.height
    };
  }
  return rectToClientRect(rect);
}
function getClippingElementAncestors(element, cache) {
  const cachedResult = cache.get(element);
  if (cachedResult) {
    return cachedResult;
  }
  let result = getOverflowAncestors(element, [], false).filter((el) => isElement(el) && getNodeName(el) !== "body");
  let lastKeptComputedStyle = null;
  const elementIsFixed = getComputedStyle2(element).position === "fixed";
  let currentNode = elementIsFixed ? getParentNode(element) : element;
  while (isElement(currentNode) && !isLastTraversableNode(currentNode)) {
    const computedStyle = getComputedStyle2(currentNode);
    const currentNodeIsContaining = isContainingBlock(currentNode);
    const lastPosition = lastKeptComputedStyle ? lastKeptComputedStyle.position : elementIsFixed ? "fixed" : "";
    const shouldDropCurrentNode = !currentNodeIsContaining && (lastPosition === "fixed" || lastPosition === "absolute" && computedStyle.position === "static");
    if (shouldDropCurrentNode) {
      result = result.filter((ancestor) => ancestor !== currentNode);
    } else {
      lastKeptComputedStyle = computedStyle;
    }
    currentNode = getParentNode(currentNode);
  }
  cache.set(element, result);
  return result;
}
function getClippingRect(_ref) {
  let {
    element,
    boundary,
    rootBoundary,
    strategy
  } = _ref;
  const elementClippingAncestors = boundary === "clippingAncestors" ? isTopLayer(element) ? [] : getClippingElementAncestors(element, this._c) : [].concat(boundary);
  const clippingAncestors = [...elementClippingAncestors, rootBoundary];
  const firstRect = getClientRectFromClippingAncestor(element, clippingAncestors[0], strategy);
  let top = firstRect.top;
  let right = firstRect.right;
  let bottom = firstRect.bottom;
  let left = firstRect.left;
  for (let i = 1; i < clippingAncestors.length; i++) {
    const rect = getClientRectFromClippingAncestor(element, clippingAncestors[i], strategy);
    top = max(rect.top, top);
    right = min(rect.right, right);
    bottom = min(rect.bottom, bottom);
    left = max(rect.left, left);
  }
  return {
    width: right - left,
    height: bottom - top,
    x: left,
    y: top
  };
}
function getDimensions(element) {
  const {
    width,
    height
  } = getCssDimensions(element);
  return {
    width,
    height
  };
}
function getRectRelativeToOffsetParent(element, offsetParent, strategy) {
  const isOffsetParentAnElement = isHTMLElement(offsetParent);
  const documentElement = getDocumentElement(offsetParent);
  const isFixed = strategy === "fixed";
  const rect = getBoundingClientRect(element, true, isFixed, offsetParent);
  let scroll = {
    scrollLeft: 0,
    scrollTop: 0
  };
  const offsets = createCoords(0);
  if (isOffsetParentAnElement || !isFixed) {
    if (getNodeName(offsetParent) !== "body" || isOverflowElement(documentElement)) {
      scroll = getNodeScroll(offsetParent);
    }
    if (isOffsetParentAnElement) {
      const offsetRect = getBoundingClientRect(offsetParent, true, isFixed, offsetParent);
      offsets.x = offsetRect.x + offsetParent.clientLeft;
      offsets.y = offsetRect.y + offsetParent.clientTop;
    }
  }
  if (!isOffsetParentAnElement && documentElement) {
    offsets.x = getWindowScrollBarX(documentElement);
  }
  const htmlOffset = documentElement && !isOffsetParentAnElement && !isFixed ? getHTMLOffset(documentElement, scroll) : createCoords(0);
  const x = rect.left + scroll.scrollLeft - offsets.x - htmlOffset.x;
  const y = rect.top + scroll.scrollTop - offsets.y - htmlOffset.y;
  return {
    x,
    y,
    width: rect.width,
    height: rect.height
  };
}
function isStaticPositioned(element) {
  return getComputedStyle2(element).position === "static";
}
function getTrueOffsetParent(element, polyfill) {
  if (!isHTMLElement(element) || getComputedStyle2(element).position === "fixed") {
    return null;
  }
  if (polyfill) {
    return polyfill(element);
  }
  let rawOffsetParent = element.offsetParent;
  if (getDocumentElement(element) === rawOffsetParent) {
    rawOffsetParent = rawOffsetParent.ownerDocument.body;
  }
  return rawOffsetParent;
}
function getOffsetParent(element, polyfill) {
  const win = getWindow(element);
  if (isTopLayer(element)) {
    return win;
  }
  if (!isHTMLElement(element)) {
    let svgOffsetParent = getParentNode(element);
    while (svgOffsetParent && !isLastTraversableNode(svgOffsetParent)) {
      if (isElement(svgOffsetParent) && !isStaticPositioned(svgOffsetParent)) {
        return svgOffsetParent;
      }
      svgOffsetParent = getParentNode(svgOffsetParent);
    }
    return win;
  }
  let offsetParent = getTrueOffsetParent(element, polyfill);
  while (offsetParent && isTableElement(offsetParent) && isStaticPositioned(offsetParent)) {
    offsetParent = getTrueOffsetParent(offsetParent, polyfill);
  }
  if (offsetParent && isLastTraversableNode(offsetParent) && isStaticPositioned(offsetParent) && !isContainingBlock(offsetParent)) {
    return win;
  }
  return offsetParent || getContainingBlock(element) || win;
}
var getElementRects = async function(data) {
  const getOffsetParentFn = this.getOffsetParent || getOffsetParent;
  const getDimensionsFn = this.getDimensions;
  const floatingDimensions = await getDimensionsFn(data.floating);
  return {
    reference: getRectRelativeToOffsetParent(data.reference, await getOffsetParentFn(data.floating), data.strategy),
    floating: {
      x: 0,
      y: 0,
      width: floatingDimensions.width,
      height: floatingDimensions.height
    }
  };
};
function isRTL(element) {
  return getComputedStyle2(element).direction === "rtl";
}
var platform = {
  convertOffsetParentRelativeRectToViewportRelativeRect,
  getDocumentElement,
  getClippingRect,
  getOffsetParent,
  getElementRects,
  getClientRects,
  getDimensions,
  getScale,
  isElement,
  isRTL
};
function rectsAreEqual(a, b) {
  return a.x === b.x && a.y === b.y && a.width === b.width && a.height === b.height;
}
function observeMove(element, onMove, ancestorResize) {
  let io = null;
  let timeoutId;
  const root = getDocumentElement(element);
  function cleanup() {
    var _io;
    clearTimeout(timeoutId);
    (_io = io) == null || _io.disconnect();
    io = null;
  }
  function refresh(skip, threshold) {
    if (skip === void 0) {
      skip = false;
    }
    if (threshold === void 0) {
      threshold = 1;
    }
    cleanup();
    const elementRectForRootMargin = element.getBoundingClientRect();
    const {
      left,
      top,
      width,
      height
    } = elementRectForRootMargin;
    if (!skip) {
      onMove();
    }
    if (!width || !height) {
      return;
    }
    const insetTop = floor(top);
    const insetRight = floor(root.clientWidth - (left + width));
    const insetBottom = floor(root.clientHeight - (top + height));
    const insetLeft = floor(left);
    const rootMargin = -insetTop + "px " + -insetRight + "px " + -insetBottom + "px " + -insetLeft + "px";
    const options = {
      rootMargin,
      threshold: max(0, min(1, threshold)) || 1
    };
    let isFirstUpdate = true;
    function handleObserve(entries) {
      const ratio = entries[0].intersectionRatio;
      if (!rectsAreEqual(elementRectForRootMargin, element.getBoundingClientRect())) {
        return refresh();
      }
      if (ratio !== threshold) {
        if (!isFirstUpdate) {
          return refresh();
        }
        if (!ratio) {
          timeoutId = setTimeout(() => {
            refresh(false, 1e-7);
          }, 1e3);
        } else {
          refresh(false, ratio);
        }
      }
      isFirstUpdate = false;
    }
    try {
      io = new IntersectionObserver(handleObserve, {
        ...options,
        // Handle <iframe>s
        root: root.ownerDocument
      });
    } catch (_e) {
      io = new IntersectionObserver(handleObserve, options);
    }
    io.observe(element);
  }
  const win = getWindow(element);
  const handleResize = () => refresh(ancestorResize);
  win.addEventListener("resize", handleResize);
  refresh(true);
  return () => {
    win.removeEventListener("resize", handleResize);
    cleanup();
  };
}
function autoUpdate(reference, floating, update, options) {
  if (options === void 0) {
    options = {};
  }
  const {
    ancestorScroll = true,
    ancestorResize = true,
    elementResize = typeof ResizeObserver === "function",
    layoutShift = typeof IntersectionObserver === "function",
    animationFrame = false
  } = options;
  const referenceEl = unwrapElement(reference);
  const ancestors = ancestorScroll || ancestorResize ? [...referenceEl ? getOverflowAncestors(referenceEl) : [], ...floating ? getOverflowAncestors(floating) : []] : [];
  ancestors.forEach((ancestor) => {
    ancestorScroll && ancestor.addEventListener("scroll", update);
    ancestorResize && ancestor.addEventListener("resize", update);
  });
  const cleanupIo = referenceEl && layoutShift ? observeMove(referenceEl, update, ancestorResize) : null;
  let reobserveFrame = -1;
  let resizeObserver = null;
  if (elementResize) {
    resizeObserver = new ResizeObserver((_ref) => {
      let [firstEntry] = _ref;
      if (firstEntry && firstEntry.target === referenceEl && resizeObserver && floating) {
        resizeObserver.unobserve(floating);
        cancelAnimationFrame(reobserveFrame);
        reobserveFrame = requestAnimationFrame(() => {
          var _resizeObserver;
          (_resizeObserver = resizeObserver) == null || _resizeObserver.observe(floating);
        });
      }
      update();
    });
    if (referenceEl && !animationFrame) {
      resizeObserver.observe(referenceEl);
    }
    if (floating) {
      resizeObserver.observe(floating);
    }
  }
  let frameId;
  let prevRefRect = animationFrame ? getBoundingClientRect(reference) : null;
  if (animationFrame) {
    frameLoop();
  }
  function frameLoop() {
    const nextRefRect = getBoundingClientRect(reference);
    if (prevRefRect && !rectsAreEqual(prevRefRect, nextRefRect)) {
      update();
    }
    prevRefRect = nextRefRect;
    frameId = requestAnimationFrame(frameLoop);
  }
  update();
  return () => {
    var _resizeObserver2;
    ancestors.forEach((ancestor) => {
      ancestorScroll && ancestor.removeEventListener("scroll", update);
      ancestorResize && ancestor.removeEventListener("resize", update);
    });
    cleanupIo == null || cleanupIo();
    (_resizeObserver2 = resizeObserver) == null || _resizeObserver2.disconnect();
    resizeObserver = null;
    if (animationFrame) {
      cancelAnimationFrame(frameId);
    }
  };
}
var offset2 = offset;
var shift2 = shift;
var flip2 = flip;
var size2 = size;
var computePosition2 = (reference, floating, options) => {
  const cache = /* @__PURE__ */ new Map();
  const mergedOptions = options != null ? options : {};
  const platformWithCache = {
    ...platform,
    ...mergedOptions.platform,
    _c: cache
  };
  return computePosition(reference, floating, {
    ...mergedOptions,
    platform: platformWithCache
  });
};

// js/hooks/_combobox.js
var TYPEAHEAD_RESET_MS = 500;
var POPUP_OFFSET = 4;
var VIEWPORT_MARGIN = 8;
var FOCUSABLE = 'a[href], button, input, select, textarea, [tabindex]:not([tabindex="-1"])';
var SELECT_ALL_BUTTONS = '[data-part="select-all-button"], [data-part="deselect-all-button"]';
var ROWS = '[data-part="option"], [data-part="create"]';
var CREATE = "\0create";
var SEARCH_KEYS = /* @__PURE__ */ new Set(["ArrowDown", "ArrowUp", "Enter", "Home", "End"]);
function normalizeText(text) {
  return String(text ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
}
function matchesQuery(label, query) {
  const needle = normalizeText(query).trim();
  return needle === "" || normalizeText(label).includes(needle);
}
function nextEnabledIndex(enabled, current, direction) {
  const indexes = enabled.flatMap((isEnabled, index) => isEnabled ? [index] : []);
  if (indexes.length === 0) return -1;
  const first = indexes[0];
  const last = indexes[indexes.length - 1];
  switch (direction) {
    case "first":
      return first;
    case "last":
      return last;
    case "next":
      if (current < 0) return first;
      return indexes.find((index) => index > current) ?? (enabled[current] ? current : last);
    case "previous":
      if (current < 0) return last;
      return indexes.findLast((index) => index < current) ?? (enabled[current] ? current : first);
    default:
      return current;
  }
}
function typeaheadIndex(labels, enabled, buffer, current) {
  const normalized = normalizeText(buffer);
  if (normalized === "") return -1;
  const repeated = [...normalized].every((char) => char === normalized[0]);
  const prefix = repeated ? normalized[0] : normalized;
  const start = repeated || current < 0 ? current + 1 : current;
  const count = labels.length;
  for (let step = 0; step < count; step++) {
    const index = (start + step) % count;
    if (enabled[index] && normalizeText(labels[index]).startsWith(prefix)) return index;
  }
  return -1;
}
function cssLimit(value, base) {
  const number = parseFloat(value);
  if (Number.isNaN(number)) return Infinity;
  return value.trim().endsWith("%") ? base * number / 100 : number;
}
function resolveText(text, options, selectedValues) {
  const value = String(text ?? "").trim();
  if (value === "") return { type: "none" };
  const key = value.toLowerCase();
  const same = (other) => String(other ?? "").trim().toLowerCase() === key;
  const option = options.find((option2) => same(option2.label)) ?? options.find((option2) => same(option2.value));
  if (option) return option.disabled ? { type: "none" } : { type: "option", value: option.value };
  const selected = selectedValues.find(same);
  if (selected !== void 0) return { type: "selected", value: selected };
  return { type: "create", value };
}
function fill(text, value) {
  return String(text ?? "").replace("%{value}", () => value);
}
function joiner(separator) {
  return separator.trim() === "" ? separator : `${separator} `;
}
function isPrintableKey(event) {
  return event.key.length === 1 && !event.ctrlKey && !event.metaKey && !event.altKey;
}
var combobox_default = {
  mounted() {
    this.isOpen = false;
    this.query = "";
    this.activeValue = null;
    this.labels = /* @__PURE__ */ new Map();
    this.typeahead = "";
    this.typeaheadTimer = null;
    this.searchTimer = null;
    this.searchSeq = 0;
    this.searchPending = false;
    this.announces = false;
    this.lastPushedQuery = "";
    this.closeOnFocusMove = false;
    this.openController = null;
    this.stopAutoUpdate = null;
    this.popupMaxHeight = Infinity;
    this.popupMaxWidth = Infinity;
    this.popupWidth = 0;
    this.activation = null;
    this.activationController = null;
    this.controller = new AbortController();
    const options = { signal: this.controller.signal };
    const on = (type, handler) => {
      this.el.addEventListener(type, (event) => {
        if (this.isInteractive()) handler(event);
      }, options);
    };
    on("click", (event) => this.handleClick(event));
    on("mousedown", (event) => this.handleMousedown(event));
    on("pointermove", (event) => this.handlePointermove(event));
    on("keydown", (event) => this.handleKeydown(event));
    on("keyup", (event) => this.handleKeyup(event));
    on("focusout", (event) => this.handleFocusout(event));
    on("focusin", () => {
      if (this.isOpen) this.syncOpenState();
    });
    on("input", (event) => this.handleSearchEvent(event));
    on("change", (event) => this.handleSearchEvent(event));
    on("combobox:open", () => this.open());
    on("combobox:close", () => this.close());
    on("combobox:clear", () => this.setSelection([]));
    on("combobox:select-all", () => this.selectAll());
    document.addEventListener("reset", (event) => {
      if (this.isInteractive() && event.target === this.part("anchor")?.form && !event.defaultPrevented) this.handleReset();
    }, options);
    this.rememberLabels();
  },
  beforeUpdate() {
    this.focusedBeforeUpdate = this.el.contains(document.activeElement);
  },
  updated() {
    const hadFocus = this.focusedBeforeUpdate;
    this.focusedBeforeUpdate = false;
    if (!this.isInteractive()) {
      this.close();
      return;
    }
    this.rememberLabels();
    this.syncOptions(this.selectedValues());
    const input = this.textInput();
    if (input && (this.isOpen || this.isTags()) && input.value !== this.query) input.value = this.query;
    if (this.isOpen) {
      const popup = this.part("popup");
      if (!popup) {
        this.close();
        return;
      }
      if (!popup.matches(":popover-open")) popup.showPopover();
      if (hadFocus && !this.el.contains(document.activeElement)) {
        this.focusHome()?.focus({ preventScroll: true });
      }
      this.filterOptions();
      const active = this.activeOption();
      const fallback = this.awaitsResults() ? null : this.defaultActiveValue();
      this.setActive(active && this.isNavigable(active) ? this.activeValue : fallback, { scroll: false });
      this.startPositioning();
    }
    this.el.toggleAttribute("data-loading", this.searchPending);
    this.part("listbox")?.toggleAttribute("aria-busy", this.searchPending);
    this.syncOpenState();
    if (this.activation && this.part("popup")) {
      const { keys, cancelled } = this.activation;
      this.endActivation();
      if (!cancelled) {
        this.open();
        this.replayKeys(keys);
      }
    }
  },
  destroyed() {
    this.controller.abort();
    this.openController?.abort();
    this.activationController?.abort();
    this.stopPositioning();
    clearTimeout(this.typeaheadTimer);
    clearTimeout(this.searchTimer);
  },
  // Parts
  part(name) {
    return this.el.querySelector(`[data-part="${name}"]`);
  },
  mode() {
    return this.el.dataset.mode;
  },
  isTags() {
    return this.mode() === "tags";
  },
  // The text input: the search input of a combobox, the input of a tags
  // input.
  textInput() {
    return this.part("search") ?? this.part("input");
  },
  // The element that marks the active option while the popup is open: the
  // trigger of a select, the text input otherwise.
  activeOwner() {
    return this.mode() === "select" ? this.part("trigger") : this.textInput();
  },
  // Where the focus goes after a change with the pointer: the text input
  // while it is visible, else the trigger.
  focusHome() {
    if (this.isTags() || this.isOpen && this.part("search")) return this.textInput();
    return this.part("trigger");
  },
  isInteractive() {
    return this.el.hasAttribute("phx-hook");
  },
  options() {
    const listbox = this.part("listbox");
    return listbox ? Array.from(listbox.querySelectorAll('[data-part="option"]')) : [];
  },
  optionByValue(value) {
    if (value === null) return null;
    return this.options().find((option) => option.dataset.value === value) || null;
  },
  // The rows the keyboard and the pointer can activate: the row that adds the
  // typed text, if the combobox is creatable, and the options.
  rows() {
    const listbox = this.part("listbox");
    return listbox ? Array.from(listbox.querySelectorAll(ROWS)) : [];
  },
  keyOf(row) {
    return row.dataset.part === "create" ? CREATE : row.dataset.value;
  },
  activeOption() {
    if (this.activeValue === null) return null;
    return this.rows().find((row) => this.keyOf(row) === this.activeValue) || null;
  },
  // A tags input adds typed texts as values.
  isCreatable() {
    return this.isTags();
  },
  separator() {
    return this.el.dataset.separator || null;
  },
  isMultiple() {
    return this.el.hasAttribute("data-multiple");
  },
  max() {
    const max2 = parseInt(this.el.dataset.max, 10);
    return Number.isNaN(max2) ? Infinity : max2;
  },
  isServerSearch() {
    return this.el.hasAttribute("data-on-search");
  },
  isVisible(option) {
    return !option.hidden && !option.closest('[data-part="group"]')?.hidden;
  },
  isNavigable(option) {
    return this.isVisible(option) && option.getAttribute("aria-disabled") !== "true";
  },
  firstNavigableValue() {
    const row = this.rows().find((row2) => this.isNavigable(row2));
    return row ? this.keyOf(row) : null;
  },
  label(value) {
    return this.labels.get(value) ?? value;
  },
  // Remembers the label of every value the hook has seen, so it can label a
  // badge whose option the server no longer renders, e.g. after a search.
  rememberLabels() {
    for (const option of this.options()) this.labels.set(option.dataset.value, option.dataset.label);
    for (const badge of this.el.querySelectorAll('[data-part="badge"]')) {
      const label = badge.querySelector('[data-part="badge-label"]');
      if (label) this.labels.set(badge.dataset.value, label.textContent);
    }
    const anchor = this.part("anchor");
    const valueLabel = this.part("value-label");
    if (!this.isMultiple() && anchor?.value && valueLabel && !valueLabel.hidden) {
      this.labels.set(anchor.value, valueLabel.textContent);
    }
  },
  // Selection
  selectedValues() {
    const anchor = this.part("anchor");
    if (!anchor) return [];
    if (!this.isMultiple()) return anchor.value === "" ? [] : [anchor.value];
    return Array.from(this.part("inputs").querySelectorAll('input[type="hidden"]'), (input) => input.value);
  },
  setSelection(values) {
    const current = this.selectedValues();
    if (values.length === current.length && values.every((value, index) => value === current[index])) return;
    this.writeInputs(values);
    this.renderSelection(values);
    this.syncOptions(values);
    if (this.isCreatable() && this.isOpen) this.filterOptions();
    if (this.isTags()) this.announceChange(current, values);
    this.notify(values);
  },
  // Tells screen readers which values a tags input added and removed: its
  // values are buttons outside the listbox, whose changes they don't notice.
  announceChange(before, after) {
    const status = this.part("status");
    if (!status) return;
    const removed = before.filter((value) => !after.includes(value));
    const added = after.filter((value) => !before.includes(value));
    this.writeStatus([
      ...removed.map((value) => fill(status.dataset.removedText, this.label(value))),
      ...added.map((value) => fill(status.dataset.addedText, this.label(value)))
    ].join(" "));
  },
  writeInputs(values) {
    const anchor = this.part("anchor");
    if (!anchor) return;
    if (!this.isMultiple()) {
      anchor.value = values[0] ?? "";
      return;
    }
    const container = this.part("inputs");
    const existing = Array.from(container.querySelectorAll('input[type="hidden"]'));
    this.reconcile(container, existing, values, (input) => input.value, (value) => {
      const input = document.createElement("input");
      input.type = "hidden";
      if (anchor.name) input.name = `${anchor.name}[]`;
      input.value = value;
      if (anchor.hasAttribute("form")) input.setAttribute("form", anchor.getAttribute("form"));
      return input;
    });
  },
  renderSelection(values) {
    const placeholder = this.part("placeholder");
    if (placeholder) placeholder.hidden = values.length > 0;
    const clear = this.part("clear");
    if (clear) clear.hidden = values.length === 0;
    if (!this.isMultiple()) {
      const valueLabel = this.part("value-label");
      if (!valueLabel) return;
      valueLabel.hidden = values.length === 0;
      valueLabel.textContent = values.length === 0 ? "" : this.label(values[0]);
      return;
    }
    const count = this.part("value-count");
    if (count) {
      count.hidden = values.length === 0;
      this.part("value-count-number").textContent = String(values.length);
      return;
    }
    const container = this.part("value");
    const template = this.part("badge-template");
    if (!container || !template) return;
    const existing = Array.from(container.querySelectorAll('[data-part="badge"]'));
    this.reconcile(container, existing, values, (badge) => badge.dataset.value, (value) => {
      const badge = template.content.firstElementChild.cloneNode(true);
      badge.dataset.value = value;
      badge.querySelector('[data-part="badge-label"]').textContent = this.label(value);
      const remove = badge.querySelector('button[data-part="badge-remove"]');
      if (remove) remove.setAttribute("aria-label", fill(this.el.dataset.removeLabel, this.label(value)));
      return badge;
    });
    if (this.isTags()) container.hidden = values.length === 0;
  },
  // Makes the children of `container` one element per value, in order. It
  // keeps the elements of values that stay selected instead of re-creating
  // them, so the patch that follows the change finds them as rendered.
  reconcile(container, elements, values, valueOf, create) {
    const byValue = new Map(elements.map((element) => [valueOf(element), element]));
    for (const element of elements) {
      if (!values.includes(valueOf(element))) element.remove();
    }
    for (const value of values) container.appendChild(byValue.get(value) ?? create(value));
  },
  // Marks the selected options and, once `max` values are selected, disables
  // the others. Options the server disabled keep `data-disabled`.
  syncOptions(values) {
    const maxReached = this.isMultiple() && values.length >= this.max();
    for (const option of this.options()) {
      const selected = values.includes(option.dataset.value);
      option.setAttribute("aria-selected", String(selected));
      const disabled = option.hasAttribute("data-disabled") || maxReached && !selected;
      if (disabled) option.setAttribute("aria-disabled", "true");
      else option.removeAttribute("aria-disabled");
    }
    this.syncSelectAll(values);
  },
  // The values "select all" and "deselect all" act on: the options the search
  // shows, except the ones the server disabled.
  selectableValues() {
    return this.options().filter((option) => this.isVisible(option) && !option.hasAttribute("data-disabled")).map((option) => option.dataset.value);
  },
  // Shows the number of selected values and marks the button that has nothing
  // to do. `aria-disabled` instead of `disabled`: a button that disables
  // itself while it has focus would drop the focus to the body.
  syncSelectAll(values) {
    const count = this.part("selected-count");
    if (!count) return;
    count.textContent = String(values.length);
    const selectable = this.selectableValues();
    const selected = selectable.filter((value) => values.includes(value)).length;
    this.setAriaDisabled(this.part("select-all-button"), selected === selectable.length);
    this.setAriaDisabled(this.part("deselect-all-button"), selected === 0);
  },
  setAriaDisabled(element, disabled) {
    if (!element) return;
    if (disabled) element.setAttribute("aria-disabled", "true");
    else element.removeAttribute("aria-disabled");
  },
  notify(values) {
    const anchor = this.part("anchor");
    anchor.dispatchEvent(new window.Event("input", { bubbles: true }));
    anchor.dispatchEvent(new window.Event("change", { bubbles: true }));
    const value = this.isMultiple() ? values : values[0] ?? "";
    this.el.dispatchEvent(new window.CustomEvent("combobox:change", { bubbles: true, detail: { value } }));
  },
  choose(option) {
    if (!option || option.getAttribute("aria-disabled") === "true") return;
    if (option.dataset.part === "create") {
      this.acceptText();
      this.close();
      return;
    }
    const value = option.dataset.value;
    const values = this.selectedValues();
    if (!this.isMultiple()) {
      this.setSelection([value]);
      this.close({ focus: true });
      return;
    }
    this.setActive(value, { scroll: false });
    this.setSelection(values.includes(value) ? values.filter((v) => v !== value) : [...values, value]);
    if (this.isTags()) this.clearText();
  },
  // Options as `resolveText` takes them.
  optionData() {
    return this.options().map((option) => ({
      label: option.dataset.label,
      value: option.dataset.value,
      disabled: option.hasAttribute("data-disabled")
    }));
  },
  // Adds typed texts to the values of a tags input: a text that stands for an
  // option selects it, any other text becomes a new value, up to `max`.
  // Returns the texts that are not among the values now, trimmed: one that
  // stands for a disabled option and one without room. Blank texts are
  // skipped.
  addTexts(texts) {
    const options = this.optionData();
    let values = this.selectedValues();
    const rejected = [];
    for (const text of texts) {
      const resolved = resolveText(text, options, values);
      if (resolved.type === "none") {
        if (text.trim() !== "") rejected.push(text.trim());
      } else if (resolved.type === "selected" || values.includes(resolved.value)) {
        continue;
      } else if (values.length >= this.max()) {
        rejected.push(text.trim());
      } else {
        values = [...values, resolved.value];
      }
    }
    this.setSelection(values);
    return rejected;
  },
  // Adds the text of a tags input as values, split at the separator, and
  // empties the input. The texts that can't be added stay, so the admin sees
  // that they were not taken.
  acceptText() {
    const input = this.textInput();
    if (!input || input.value.trim() === "") return;
    const separator = this.separator();
    const rejected = this.addTexts(separator ? input.value.split(separator) : [input.value]);
    if (rejected.length === 0) {
      this.clearText();
    } else if (separator) {
      input.value = rejected.join(joiner(separator));
      this.query = input.value;
    }
  },
  remove(value) {
    this.setSelection(this.selectedValues().filter((v) => v !== value));
  },
  // Removes the value of a button of a tags input and moves the focus to the
  // button that takes its place, or to the input after the last one.
  removeTag(badge) {
    const container = this.part("value");
    const index = Array.from(container.querySelectorAll('[data-part="badge"]')).indexOf(badge);
    this.remove(badge.dataset.value);
    const rest = Array.from(container.querySelectorAll('[data-part="badge"]'));
    const next = rest[Math.min(index, rest.length - 1)];
    (next?.querySelector('[data-part="badge-remove"]') ?? this.textInput())?.focus();
  },
  selectAll() {
    if (!this.isMultiple()) return;
    const values = this.selectedValues();
    const room = this.max() - values.length;
    if (room <= 0) return;
    const added = this.options().filter((option) => this.isNavigable(option) && !values.includes(option.dataset.value)).map((option) => option.dataset.value).slice(0, room);
    this.setSelection([...values, ...added]);
  },
  // Deselects the options the search shows. Selected values it hides stay.
  deselectAll() {
    const selectable = this.selectableValues();
    this.setSelection(this.selectedValues().filter((value) => !selectable.includes(value)));
  },
  // Open state
  open() {
    const popup = this.part("popup");
    if (this.isOpen) return;
    if (!popup) {
      this.activate();
      return;
    }
    if (!popup.matches(":popover-open")) popup.showPopover();
    this.isOpen = true;
    this.attachOpenListeners();
    this.filterOptions();
    const selected = !this.isTags() && this.selectedValues().map((value) => this.optionByValue(value)).find((option) => option && this.isNavigable(option));
    this.setActive(selected ? selected.dataset.value : this.defaultActiveValue(), { scroll: false });
    this.syncOpenState();
    this.part("search")?.focus({ preventScroll: true });
    Object.assign(popup.style, { maxHeight: "", maxWidth: "", minWidth: "" });
    const style = getComputedStyle(popup);
    this.popupMaxHeight = cssLimit(style.maxHeight, window.innerHeight);
    this.popupMaxWidth = cssLimit(style.maxWidth, window.innerWidth);
    this.popupWidth = 0;
    this.startPositioning().then(() => {
      if (this.isOpen) this.activeOption()?.scrollIntoView({ block: "nearest" });
    });
    if (this.el.dataset.onOpen) this.pushToServer(this.el.dataset.onOpen, { id: this.el.id });
    this.el.dispatchEvent(new window.CustomEvent("combobox:opened", { bubbles: true }));
  },
  close({ focus = false } = {}) {
    if (!this.isOpen) return;
    this.isOpen = false;
    this.closeOnFocusMove = false;
    this.openController?.abort();
    this.openController = null;
    this.stopPositioning();
    if (focus) this.focusHome()?.focus();
    const popup = this.part("popup");
    if (popup?.matches(":popover-open")) popup.hidePopover();
    this.typeahead = "";
    clearTimeout(this.typeaheadTimer);
    this.setActive(null);
    if (!this.isTags()) this.resetQuery();
    this.announces = false;
    this.syncStatus(0);
    this.syncOpenState();
    this.el.dispatchEvent(new window.CustomEvent("combobox:closed", { bubbles: true }));
  },
  toggle() {
    if (this.isOpen) this.close({ focus: true });
    else this.open();
  },
  // With `on_activate`, the server renders the popup only when the admin
  // first opens the component: push the event once, remember the keys typed
  // until the reply, and let `updated` open the popup.
  activate(keys = "") {
    const event = this.el.dataset.onActivate;
    if (!event) return;
    if (this.activation) {
      this.activation.cancelled = false;
      this.activation.keys += keys;
      return;
    }
    this.activation = { keys, cancelled: false };
    this.activationController = new AbortController();
    document.addEventListener("pointerdown", (event2) => {
      if (this.activation && !this.el.contains(event2.target)) this.activation.cancelled = true;
    }, { capture: true, signal: this.activationController.signal });
    const result = this.pushToServer(event, { id: this.el.id });
    const settle = () => {
      if (!this.part("popup")) this.endActivation();
    };
    if (result && typeof result.then === "function") result.then(settle, settle);
  },
  endActivation() {
    this.activation = null;
    this.activationController?.abort();
    this.activationController = null;
  },
  awaitsActivation() {
    return Boolean(this.el.dataset.onActivate) && !this.part("popup");
  },
  // Applies the characters typed before the popup was there: they jump to an
  // option of a select and go into the search input of a combobox.
  replayKeys(keys) {
    if (keys === "" || !this.isOpen) return;
    const search = this.part("search");
    if (search) {
      search.value += keys;
      this.search(search.value);
      return;
    }
    for (const key of keys) this.typeaheadKey(key);
  },
  syncOpenState() {
    const trigger = this.part("trigger");
    const input = this.textInput();
    trigger?.setAttribute("aria-expanded", String(this.isOpen));
    if (input?.getAttribute("role") === "combobox") input.setAttribute("aria-expanded", String(this.isOpen));
    this.el.toggleAttribute("data-open", this.isOpen);
    const owner = this.activeOwner();
    const active = this.isOpen && this.activeOption();
    trigger?.removeAttribute("aria-activedescendant");
    input?.removeAttribute("aria-activedescendant");
    if (owner && active && this.isVisible(active)) owner.setAttribute("aria-activedescendant", active.id);
  },
  attachOpenListeners() {
    this.openController = new AbortController();
    const signal = this.openController.signal;
    document.addEventListener("pointerdown", (event) => this.handleDocumentPointerdown(event), { capture: true, signal });
  },
  // Position
  // Keeps the popup next to the control while it is open: `autoUpdate`
  // repositions it when an ancestor scrolls, the window resizes, or the
  // control or the popup change their size or place. Returns the promise of
  // the first positioning.
  startPositioning() {
    this.stopPositioning();
    const popup = this.part("popup");
    const control = this.part("control");
    if (!this.isOpen || !popup || !control) return Promise.resolve();
    let first = null;
    this.stopAutoUpdate = autoUpdate(control, popup, () => {
      const positioned = this.position(control, popup);
      first ??= positioned;
    });
    return first ?? Promise.resolve();
  },
  stopPositioning() {
    this.stopAutoUpdate?.();
    this.stopAutoUpdate = null;
  },
  // The popup opens below the control and flips above it when it does not
  // fit below. It stays inside the viewport and is never taller than the room
  // on its side or larger than its classes allow. It is at least as wide as
  // the control, also when its classes allow less: a minimum width wins over
  // a maximum width. While it is open it keeps the width it has reached, so
  // that it does not jump when a search leaves only short options.
  position(control, popup) {
    return computePosition2(control, popup, {
      strategy: "fixed",
      placement: "bottom-start",
      middleware: [
        offset2(POPUP_OFFSET),
        flip2({ padding: VIEWPORT_MARGIN }),
        shift2({ padding: VIEWPORT_MARGIN }),
        size2({
          padding: VIEWPORT_MARGIN,
          apply: ({ availableWidth, availableHeight, rects }) => {
            const room = Math.max(0, availableWidth);
            this.popupWidth = Math.max(this.popupWidth, rects.floating.width);
            Object.assign(popup.style, {
              minWidth: `${Math.min(Math.max(rects.reference.width, this.popupWidth), room)}px`,
              maxWidth: `${Math.min(room, this.popupMaxWidth)}px`,
              maxHeight: `${Math.max(0, Math.min(availableHeight, this.popupMaxHeight))}px`
            });
          }
        })
      ]
    }).then(({ x, y, placement }) => {
      if (!this.isOpen) return;
      Object.assign(popup.style, { left: `${x}px`, top: `${y}px` });
      popup.dataset.placement = placement.split("-")[0];
    });
  },
  // Active option
  setActive(value, { scroll = true } = {}) {
    this.activeValue = value;
    for (const row of this.rows()) row.toggleAttribute("data-active", value !== null && this.keyOf(row) === value);
    const active = this.activeOption();
    if (active && scroll) active.scrollIntoView({ block: "nearest" });
    this.syncOpenState();
  },
  moveActive(direction) {
    const rows = this.rows();
    const enabled = rows.map((row) => this.isNavigable(row));
    const current = rows.findIndex((row) => this.keyOf(row) === this.activeValue);
    const index = nextEnabledIndex(enabled, current, direction);
    if (index >= 0) this.setActive(this.keyOf(rows[index]));
  },
  typeaheadKey(key) {
    clearTimeout(this.typeaheadTimer);
    this.typeahead += key;
    this.typeaheadTimer = setTimeout(() => {
      this.typeahead = "";
    }, TYPEAHEAD_RESET_MS);
    this.open();
    const options = this.options();
    const index = typeaheadIndex(
      options.map((option) => option.dataset.label),
      options.map((option) => this.isNavigable(option)),
      this.typeahead,
      options.findIndex((option) => option.dataset.value === this.activeValue)
    );
    if (index >= 0) this.setActive(options[index].dataset.value);
  },
  // Search
  // Hides the options that don't match the query (local search only), the
  // groups without a visible option, and shows the empty state when no option
  // is visible.
  filterOptions() {
    const local = !this.isServerSearch();
    for (const option of this.options()) {
      if (local) option.hidden = !matchesQuery(option.dataset.label, this.query);
    }
    if (this.isCreatable()) {
      const resolved = resolveText(this.query, this.optionData(), this.selectedValues());
      const option = resolved.type === "option" && this.optionByValue(resolved.value);
      if (option) option.hidden = false;
    }
    for (const group of this.el.querySelectorAll('[data-part="group"]')) {
      group.hidden = !Array.from(group.querySelectorAll('[data-part="option"]')).some((option) => !option.hidden);
    }
    const creating = this.syncCreate();
    const count = this.options().filter((option) => this.isVisible(option)).length;
    const loading = this.searchPending && count === 0;
    const empty = this.part("empty");
    if (empty) empty.hidden = loading || creating || count > 0;
    const loadingPart = this.part("loading");
    if (loadingPart) loadingPart.hidden = !loading;
    this.syncStatus(count, creating);
    this.syncSelectAll(this.selectedValues());
  },
  // Tells screen readers what a search found: they don't notice options
  // appearing and disappearing. Only once the user searched or the server was
  // asked for options, so that opening the popup stays quiet. The texts are
  // rendered by the server.
  //
  // A select only announces that the server loads its options, or that there
  // are none; the active option tells the rest. A tags input leaves the text
  // alone while there is nothing to announce, as it may tell which value was
  // added or removed.
  syncStatus(count, creating = false) {
    const status = this.part("status");
    if (!status) return;
    if (this.isTags() && !(this.isOpen && this.announces)) return;
    let text = "";
    if (this.isOpen && this.announces) {
      if (this.searchPending) text = status.dataset.loadingText ?? "";
      else if (count === 0) text = creating ? "" : status.dataset.emptyText ?? "";
      else text = (status.dataset.resultsText ?? "").replace("%{number}", String(count));
    }
    this.writeStatus(text);
  },
  writeStatus(text) {
    const status = this.part("status");
    if (status && status.textContent.trim() !== text) status.textContent = text;
  },
  // Shows the row that adds the typed text while the text is a new value and
  // the selection has room for it, and puts the text into the row. Returns
  // whether the row shows.
  syncCreate() {
    const row = this.part("create");
    if (!row) return false;
    const values = this.selectedValues();
    const resolved = resolveText(this.query, this.optionData(), values);
    const room = !this.isMultiple() || values.length < this.max();
    const creating = resolved.type === "create" && room;
    row.hidden = !creating;
    const text = row.querySelector('[data-part="create-value"]');
    if (text) text.textContent = creating ? resolved.value : "";
    return creating;
  },
  // The row a new search activates: the first one. In a tags input none, so
  // that screen readers keep announcing the typed text, and Enter adds it.
  defaultActiveValue() {
    if (this.isTags()) return null;
    return this.firstNavigableValue();
  },
  search(query) {
    this.query = query;
    if (this.isTags()) {
      this.suggest();
      return;
    }
    this.announces = true;
    if (this.isServerSearch()) {
      this.setActive(null);
      clearTimeout(this.searchTimer);
      const debounce = parseInt(this.el.dataset.searchDebounce, 10);
      this.searchTimer = setTimeout(() => this.pushSearch(query), Number.isNaN(debounce) ? 0 : debounce);
      return;
    }
    this.filterOptions();
    this.setActive(this.defaultActiveValue());
  },
  // Shows the suggestions of a tags input for its text: the popup opens while
  // the text is not blank and there is a row to show, and closes when there is
  // none.
  suggest() {
    this.announces = this.query.trim() !== "";
    if (!this.part("popup")) return;
    this.filterOptions();
    const visible = this.rows().some((row) => this.isVisible(row));
    if (!visible || !this.isOpen && !this.announces) this.close();
    else if (!this.isOpen) this.open();
    else this.setActive(null);
  },
  // Opens the popup of a tags input, if it has a row to show.
  openSuggestions() {
    if (!this.part("popup")) return;
    this.filterOptions();
    if (this.rows().some((row) => this.isVisible(row))) this.open();
  },
  // Empties the input of a tags input. An open popup stays open and shows all
  // suggestions.
  clearText() {
    const input = this.textInput();
    if (input) input.value = "";
    this.query = "";
    this.announces = false;
    if (!this.isOpen) return;
    this.filterOptions();
    const active = this.activeOption();
    this.setActive(active && this.isNavigable(active) ? this.activeValue : null, { scroll: false });
  },
  pushSearch(query) {
    this.lastPushedQuery = query;
    this.pushToServer(this.el.dataset.onSearch, { query, id: this.el.id });
  },
  // Pushes an event to the LiveView, or to `phx-target`, and shows the loading
  // state until the server replied.
  pushToServer(event, payload) {
    const seq = ++this.searchSeq;
    this.announces = true;
    this.setSearchPending(true);
    const target = this.el.getAttribute("phx-target");
    const result = target ? this.pushEventTo(target, event, payload) : this.pushEvent(event, payload);
    const done = () => {
      if (seq === this.searchSeq) this.setSearchPending(false);
    };
    if (result && typeof result.then === "function") result.then(done, done);
    else done();
    return result;
  },
  setSearchPending(pending) {
    this.searchPending = pending;
    this.el.toggleAttribute("data-loading", pending);
    this.part("listbox")?.toggleAttribute("aria-busy", pending);
    if (this.isOpen) this.filterOptions();
    if (!pending && this.isOpen && this.activeValue === null && !this.awaitsResults()) {
      this.setActive(this.defaultActiveValue(), { scroll: false });
    }
  },
  // Whether the server has not yet answered the typed query: the search waits
  // for its debounce or for the reply.
  awaitsResults() {
    return this.isServerSearch() && (this.searchPending || this.query !== this.lastPushedQuery);
  },
  resetQuery() {
    clearTimeout(this.searchTimer);
    const search = this.part("search");
    if (search) search.value = "";
    if (this.query === "" && this.lastPushedQuery === "") return;
    this.query = "";
    if (!this.isServerSearch()) this.filterOptions();
    else if (this.lastPushedQuery !== "") this.pushSearch("");
  },
  // Event handlers
  handleClick(event) {
    const target = event.target;
    const remove = target.closest('[data-part="badge-remove"]');
    if (remove) {
      const badge = remove.closest('[data-part="badge"]');
      if (this.isTags()) {
        this.removeTag(badge);
        return;
      }
      this.remove(badge.dataset.value);
      this.focusHome()?.focus();
      return;
    }
    if (target.closest('[data-part="clear"]')) {
      this.setSelection([]);
      this.focusHome()?.focus();
      return;
    }
    if (this.isTags() && target.closest('[data-part="control"]')) {
      const input = this.textInput();
      if (target === input) this.openSuggestions();
      else input?.focus();
      return;
    }
    if (target.closest('[data-part="trigger"]')) {
      this.toggle();
      return;
    }
    const button = target.closest(SELECT_ALL_BUTTONS);
    if (button) {
      if (button.getAttribute("aria-disabled") === "true") return;
      if (button.dataset.part === "select-all-button") this.selectAll();
      else this.deselectAll();
      return;
    }
    const row = target.closest(ROWS);
    if (row && this.part("listbox")?.contains(row)) this.choose(row);
  },
  // Keeps focus on the trigger or the search input when clicking an option,
  // a badge's remove control or the popup's background; otherwise the click
  // would blur them and close the popup.
  handleMousedown(event) {
    const target = event.target;
    if (target.closest('[data-part="badge-remove"]')) {
      event.preventDefault();
      return;
    }
    if (this.isTags() && target.closest('[data-part="control"]') && target !== this.textInput()) {
      event.preventDefault();
      return;
    }
    const popup = this.part("popup");
    if (!popup?.contains(target)) return;
    const focusable = target.closest(FOCUSABLE);
    if (!focusable || !popup.contains(focusable)) {
      event.preventDefault();
      return;
    }
    if (focusable.matches("a[href], button")) event.preventDefault();
  },
  handlePointermove(event) {
    const row = event.target.closest(ROWS);
    if (!this.isOpen || !row || !this.isNavigable(row)) return;
    if (this.keyOf(row) !== this.activeValue) this.setActive(this.keyOf(row), { scroll: false });
  },
  handleKeydown(event) {
    if (event.isComposing) return;
    const trigger = this.part("trigger");
    const input = this.textInput();
    let onTrigger = trigger !== null && event.target === trigger;
    let onInput = input !== null && event.target === input;
    if (event.key === "Escape") {
      if (this.isTags() && onInput && !this.isOpen && input.value !== "") {
        event.preventDefault();
        event.stopPropagation();
        this.clearText();
        return;
      }
      if (!this.isOpen) return;
      event.preventDefault();
      event.stopPropagation();
      this.close({ focus: true });
      return;
    }
    if (event.key === "Tab") {
      if (this.isOpen && !this.hasFocusableSlotContent()) this.closeOnFocusMove = true;
      return;
    }
    if (this.isTags()) {
      if (onInput) this.handleTagsKeydown(event, input);
      return;
    }
    if (onTrigger && this.isOpen && input && SEARCH_KEYS.has(event.key)) {
      input.focus({ preventScroll: true });
      onTrigger = false;
      onInput = true;
    }
    if (!onTrigger && !onInput) return;
    switch (event.key) {
      case "ArrowDown":
      case "ArrowUp":
        event.preventDefault();
        if (!this.isOpen) this.open();
        else this.moveActive(event.key === "ArrowDown" ? "next" : "previous");
        return;
      case "Home":
      case "End":
        if (!this.isOpen || onInput) return;
        event.preventDefault();
        this.moveActive(event.key === "Home" ? "first" : "last");
        return;
      case "Enter":
        event.preventDefault();
        if (!this.isOpen) this.open();
        else this.choose(this.activeOption());
        return;
      case " ":
        if (onInput) return;
        event.preventDefault();
        if (this.typeahead !== "") this.typeaheadKey(" ");
        else if (!this.isOpen) this.open();
        else this.choose(this.activeOption());
        return;
      case "Backspace":
      case "Delete":
        if (!onTrigger) return;
        event.preventDefault();
        if (this.isMultiple() && !this.part("value-count")) this.setSelection(this.selectedValues().slice(0, -1));
        else if (this.part("clear")) this.setSelection([]);
        return;
      default:
        if (!onTrigger || !isPrintableKey(event)) return;
        if (this.awaitsActivation()) {
          event.preventDefault();
          this.activate(event.key);
          return;
        }
        if (input && this.isOpen) input.focus({ preventScroll: true });
        else if (input) this.open();
        else {
          event.preventDefault();
          this.typeaheadKey(event.key);
        }
    }
  },
  // The input of a tags input keeps the focus and its keys for the text: only
  // the arrow keys, Enter and Backspace in the empty input do more.
  handleTagsKeydown(event, input) {
    switch (event.key) {
      case "ArrowDown":
      case "ArrowUp":
        if (!this.part("popup")) return;
        event.preventDefault();
        if (!this.isOpen) this.openSuggestions();
        else this.moveActive(event.key === "ArrowDown" ? "next" : "previous");
        return;
      case "Enter": {
        const active = this.isOpen ? this.activeOption() : null;
        if (active) {
          event.preventDefault();
          this.choose(active);
          return;
        }
        if (input.value.trim() === "" && !this.isOpen) return;
        event.preventDefault();
        this.acceptText();
        this.close();
        return;
      }
      case "Backspace":
        if (input.value !== "") return;
        event.preventDefault();
        this.setSelection(this.selectedValues().slice(0, -1));
    }
  },
  // A button activates on the keyup of Space; keydown already handled it.
  handleKeyup(event) {
    if (event.key === " " && event.target === this.part("trigger")) event.preventDefault();
  },
  handleFocusout(event) {
    const next = event.relatedTarget;
    const leaving = !next || !this.el.contains(next);
    if (leaving && this.isTags() && document.hasFocus()) this.acceptText();
    if (this.activation && next && !this.el.contains(next)) this.activation.cancelled = true;
    if (leaving) this.part("anchor")?.dispatchEvent(new window.Event("blur"));
    if (!this.isOpen) return;
    if (this.closeOnFocusMove || next && !this.el.contains(next)) this.close();
  },
  // A form reset brings back the selection the server rendered last, like the
  // `value` and `selected` attributes of native inputs; the root keeps it in
  // `data-default-value`, which the hook never writes. The reset event fires
  // before the browser resets the inputs, but it leaves the hook's hidden
  // inputs alone and sets the anchor to its `value` attribute, which is the
  // same render. So the selection is restored right away, before LiveView
  // sends `phx-change` with the reset values one frame later. Like a native
  // reset, it dispatches no `input`, `change` or `combobox:change`.
  handleReset() {
    const values = JSON.parse(this.el.dataset.defaultValue ?? "[]");
    if (this.isTags()) this.query = "";
    this.close();
    this.writeInputs(values);
    this.renderSelection(values);
    this.syncOptions(values);
  },
  // The text input has no name and must not reach LiveView's form handling,
  // which would send `phx-change` for every keystroke.
  handleSearchEvent(event) {
    const input = this.textInput();
    if (!input || event.target !== input) return;
    event.stopPropagation();
    if (event.type !== "input") return;
    const separator = this.isTags() && this.separator();
    if (separator && input.value.includes(separator)) {
      const texts = input.value.split(separator);
      const last = texts.pop().trimStart();
      input.value = [...this.addTexts(texts), last].join(joiner(separator));
    }
    this.search(input.value);
  },
  handleDocumentPointerdown(event) {
    const target = event.target;
    if (this.el.contains(target)) return;
    if (target.closest?.(`label[for="${this.part("trigger")?.id}"]`)) return;
    this.close();
  },
  hasFocusableSlotContent() {
    const popup = this.part("popup");
    if (!popup) return false;
    const search = this.part("search");
    return Array.from(popup.querySelectorAll(FOCUSABLE)).some(
      (element) => element !== search && !element.disabled
    );
  }
};

// js/hooks/_drag_hover.js
var drag_hover_default = {
  mounted() {
    this.dragging = 0;
    this.controller = new AbortController();
    const signal = this.controller.signal;
    this.el.addEventListener("dragenter", () => this.dragChange(this.dragging + 1), { signal });
    this.el.addEventListener("dragleave", () => this.dragChange(this.dragging - 1), { signal });
    this.el.addEventListener("drop", () => this.dragChange(0), { signal });
  },
  destroyed() {
    this.controller.abort();
  },
  dragChange(value) {
    this.dragging = value;
    this.el.firstElementChild.classList.toggle("border-primary", this.dragging > 0);
  }
};

// js/hooks/_dropdown.js
var dropdown_default = {
  mounted() {
    if (!this.triggerEl()) return;
    this.isOpen = false;
    this.mousedownInside = false;
    this.syncOpenState();
    this.handleRootMousedown = this.handleRootMousedown.bind(this);
    this.handleRootKeydown = this.handleRootKeydown.bind(this);
    this.handleDocumentMousedown = this.handleDocumentMousedown.bind(this);
    this.handleDocumentClick = this.handleDocumentClick.bind(this);
    this.handleDocumentKeydown = this.handleDocumentKeydown.bind(this);
    this.el.addEventListener("mousedown", this.handleRootMousedown);
    this.el.addEventListener("keydown", this.handleRootKeydown);
  },
  beforeUpdate() {
    this.focusedBeforeUpdate = this.el.contains(document.activeElement) ? document.activeElement : null;
  },
  updated() {
    if (this.isOpen === void 0) return;
    if (!this.menuEl()) this.close();
    this.syncOpenState();
    if (this.focusedBeforeUpdate && !this.el.contains(document.activeElement)) {
      const target = this.focusedBeforeUpdate.isConnected ? this.focusedBeforeUpdate : this.focusedBeforeUpdate.id && this.el.querySelector(`#${this.focusedBeforeUpdate.id}`);
      if (target) target.focus();
    }
    this.focusedBeforeUpdate = null;
  },
  destroyed() {
    this.detachDocumentListeners();
    this.el.removeEventListener("mousedown", this.handleRootMousedown);
    this.el.removeEventListener("keydown", this.handleRootKeydown);
  },
  triggerEl() {
    return this.el.querySelector(`#${this.el.id}-trigger`);
  },
  menuEl() {
    return this.el.querySelector(`#${this.el.id}-menu`);
  },
  open() {
    if (this.isOpen) return;
    this.isOpen = true;
    this.syncOpenState();
    this.attachDocumentListeners();
  },
  close() {
    if (!this.isOpen) return;
    this.isOpen = false;
    this.mousedownInside = false;
    this.syncOpenState();
    this.detachDocumentListeners();
  },
  syncOpenState() {
    this.el.classList.toggle("dropdown-open", this.isOpen);
    this.el.classList.toggle("dropdown-close", !this.isOpen);
    this.triggerEl()?.setAttribute("aria-expanded", this.isOpen);
    this.menuEl()?.toggleAttribute("inert", !this.isOpen);
  },
  toggle() {
    if (this.isOpen) this.close();
    else this.open();
  },
  attachDocumentListeners() {
    document.addEventListener("mousedown", this.handleDocumentMousedown, true);
    document.addEventListener("click", this.handleDocumentClick, true);
    document.addEventListener("keydown", this.handleDocumentKeydown);
  },
  detachDocumentListeners() {
    document.removeEventListener("mousedown", this.handleDocumentMousedown, true);
    document.removeEventListener("click", this.handleDocumentClick, true);
    document.removeEventListener("keydown", this.handleDocumentKeydown);
  },
  handleRootMousedown(event) {
    this.mousedownInside = true;
    const menu = this.menuEl();
    if (!menu || menu.contains(event.target)) return;
    this.toggle();
  },
  handleRootKeydown(event) {
    if (event.key !== "Enter" && event.key !== " ") return;
    if (!this.menuEl() || !this.triggerEl()?.contains(event.target)) return;
    event.preventDefault();
    this.toggle();
  },
  handleDocumentMousedown(event) {
    this.mousedownInside = this.el.contains(event.target);
  },
  handleDocumentClick(event) {
    if (this.el.contains(event.target)) return;
    if (this.mousedownInside) {
      this.mousedownInside = false;
      return;
    }
    this.close();
  },
  handleDocumentKeydown(event) {
    if (event.key !== "Escape") return;
    this.close();
    this.triggerEl()?.focus();
  }
};

// js/hooks/_preferences.js
var SESSION_PREFIX = "backpex.prefs.";
var COOKIE_NAME = "backpex_prefs";
var COOKIE_MAX_AGE = 300;
var COOKIE_MAX_BYTES = 3072;
var KEEPALIVE_MAX_BYTES = 60 * 1024;
var WIRE_VERSION = 1;
var HOOK_ELEMENT_ID = "backpex-preferences";
function hookElement() {
  return document.getElementById(HOOK_ELEMENT_ID);
}
function currentEndpointPath() {
  return hookElement()?.dataset?.preferencesPath || null;
}
function currentManifestRaw() {
  return hookElement()?.dataset?.preferencesManifest || null;
}
function currentManifest() {
  const raw = currentManifestRaw();
  if (!raw) return null;
  try {
    const manifest = JSON.parse(raw);
    if (manifest?.version !== WIRE_VERSION || !Array.isArray(manifest.routes)) return null;
    return manifest;
  } catch {
    return null;
  }
}
function parseKey(key) {
  return key.includes(":") ? key.split(":") : key.split(".");
}
function startsWithSegments(segments, prefix) {
  return prefix.every((segment, index) => segments[index] === segment);
}
function routeMatches(route, key, segments) {
  if (route.kind === "default") return true;
  if (route.kind === "exact") return route.pattern === key;
  if (route.kind === "wildcard") return startsWithSegments(segments, route.segments || []);
  return false;
}
function compareRank(left = [], right = []) {
  for (let index = 0; index < Math.max(left.length, right.length); index++) {
    const difference = (left[index] || 0) - (right[index] || 0);
    if (difference !== 0) return difference;
  }
  return 0;
}
function routeForKey(key, manifest = currentManifest()) {
  if (!manifest || typeof key !== "string") return null;
  const segments = parseKey(key);
  return manifest.routes.reduce((best, route) => {
    if (!routeMatches(route, key, segments)) return best;
    if (!best || compareRank(route.rank, best.rank) > 0) return route;
    return best;
  }, null);
}
function tokenForKey(key, manifest = currentManifest()) {
  return routeForKey(key, manifest)?.token || null;
}
function storageKey(token, key) {
  return token ? `${SESSION_PREFIX}${token}.${key}` : null;
}
function parseStorageKey(key) {
  if (!key?.startsWith(SESSION_PREFIX)) return null;
  const rest = key.slice(SESSION_PREFIX.length);
  const separator = rest.indexOf(".");
  if (separator < 1) return null;
  return { token: rest.slice(0, separator), key: rest.slice(separator + 1) };
}
function serialize(value) {
  if (typeof value === "string") return value;
  if (typeof value === "boolean" || typeof value === "number") return String(value);
  return JSON.stringify(value);
}
function deserialize(raw, fallback) {
  if (typeof fallback === "boolean") return raw === "true";
  if (typeof fallback === "number") {
    const number = Number(raw);
    return Number.isNaN(number) ? fallback : number;
  }
  if (typeof fallback === "string") return raw;
  try {
    return JSON.parse(raw);
  } catch {
    return fallback;
  }
}
function readSession(key) {
  const token = tokenForKey(key);
  const keyName = storageKey(token, key);
  if (!keyName) return null;
  try {
    return sessionStorage.getItem(keyName);
  } catch {
    return null;
  }
}
function writeSession(key, value) {
  const token = tokenForKey(key);
  const keyName = storageKey(token, key);
  if (!keyName) return;
  try {
    sessionStorage.setItem(keyName, value);
  } catch {
  }
}
function storageEntries() {
  const entries = [];
  try {
    for (let index = 0; index < sessionStorage.length; index++) {
      const storageName = sessionStorage.key(index);
      const parsed = parseStorageKey(storageName);
      if (!parsed) continue;
      const raw = sessionStorage.getItem(storageName);
      if (raw !== null) entries.push({ ...parsed, storageName, raw });
    }
  } catch {
    return [];
  }
  return entries;
}
function pruneForeignMirrors() {
  const stale = storageEntries().filter(({ key, token }) => tokenForKey(key) !== token).map(({ storageName }) => storageName);
  try {
    stale.forEach((storageName) => sessionStorage.removeItem(storageName));
  } catch {
  }
}
function cookieAttributes(maxAge) {
  const secure = window.location.protocol === "https:" ? "; Secure" : "";
  return `; path=/; max-age=${maxAge}; SameSite=Lax${secure}`;
}
function readEnvelope() {
  const entry = document.cookie.split("; ").find((cookie) => cookie.startsWith(`${COOKIE_NAME}=`));
  if (!entry) return null;
  try {
    const decoded = JSON.parse(decodeURIComponent(entry.slice(COOKIE_NAME.length + 1)));
    if (decoded?.version !== WIRE_VERSION || typeof decoded.values !== "object" || Array.isArray(decoded.values)) {
      return null;
    }
    return decoded;
  } catch {
    return null;
  }
}
function validEntry(key, entry) {
  return entry && typeof entry === "object" && !Array.isArray(entry) && typeof entry.token === "string" && entry.token === tokenForKey(key) && Object.prototype.hasOwnProperty.call(entry, "value");
}
function readPending() {
  const envelope = readEnvelope();
  if (!envelope) return {};
  return Object.fromEntries(
    Object.entries(envelope.values).filter(([key, entry]) => validEntry(key, entry))
  );
}
function writePendingMap(values) {
  const pending = { ...values };
  const encode = () => encodeURIComponent(JSON.stringify({ version: WIRE_VERSION, values: pending }));
  const oversizedKeys = Object.entries(pending).filter(([key, entry]) => {
    const encodedEntry = encodeURIComponent(
      JSON.stringify({ version: WIRE_VERSION, values: { [key]: entry } })
    );
    return encodedEntry.length > COOKIE_MAX_BYTES;
  }).map(([key]) => key);
  oversizedKeys.forEach((key) => delete pending[key]);
  if (oversizedKeys.length > 0) {
    console.warn(
      "BackpexPreferences: pending preference write exceeds the cookie budget; the first render after a reload may be stale until the POST lands."
    );
  }
  let encoded = encode();
  while (encoded.length > COOKIE_MAX_BYTES && Object.keys(pending).length > 1) {
    delete pending[Object.keys(pending)[0]];
    encoded = encode();
  }
  if (Object.keys(pending).length === 0) {
    document.cookie = `${COOKIE_NAME}=${cookieAttributes(0)}`;
  } else {
    document.cookie = `${COOKIE_NAME}=${encoded}${cookieAttributes(COOKIE_MAX_AGE)}`;
  }
}
function pruneForeignPending() {
  const envelope = readEnvelope();
  if (!envelope) {
    if (document.cookie.split("; ").some((cookie) => cookie.startsWith(`${COOKIE_NAME}=`))) {
      document.cookie = `${COOKIE_NAME}=${cookieAttributes(0)}`;
    }
    return;
  }
  writePendingMap(readPending());
}
function markPending(key, value) {
  const token = tokenForKey(key);
  if (!token) return null;
  const pending = readPending();
  delete pending[key];
  pending[key] = { token, value };
  writePendingMap(pending);
  return token;
}
function clearPending(key, value, token) {
  if (!token) return;
  const envelope = readEnvelope();
  const entry = envelope?.values?.[key];
  if (!entry || entry.token !== token) return;
  if (JSON.stringify(entry.value) !== JSON.stringify(value)) return;
  const remaining = { ...envelope.values };
  delete remaining[key];
  writePendingMap(remaining);
}
function queueIdentity(endpointPath, token, key) {
  return JSON.stringify(token ? [token, key] : [endpointPath, key]);
}
function requestBody(entries) {
  return JSON.stringify({
    preferences: entries.map(({ key, value }) => ({ key, value }))
  });
}
function byteLength(value) {
  return new TextEncoder().encode(value).byteLength;
}
async function responseJSON(response) {
  const contentType = response.headers?.get?.("content-type");
  const mediaType = contentType?.split(";", 1)[0].trim().toLowerCase();
  if (mediaType !== "application/json" && !mediaType?.endsWith("+json")) return null;
  try {
    return await response.json();
  } catch {
    return null;
  }
}
var BackpexPreferences = {
  endpointPath: null,
  manifest: null,
  scopeMarker: void 0,
  csrfToken: null,
  connectParamsCalled: false,
  replayCalled: false,
  primed: false,
  _seq: {},
  _queued: /* @__PURE__ */ new Map(),
  _inFlight: null,
  _flushScheduled: false,
  init(endpointPath) {
    this.csrfToken = document.querySelector("meta[name='csrf-token']")?.content;
    return this.syncScope(endpointPath);
  },
  // Kept as syncScope for the existing sidebar/theme hooks. The marker now
  // represents the adapter-route manifest only; endpoint changes are transport
  // changes and must not invalidate otherwise-compatible state.
  syncScope(endpointPath = currentEndpointPath()) {
    const raw = currentManifestRaw();
    const manifestChanged = this.scopeMarker !== raw;
    const endpointChanged = this.endpointPath !== endpointPath;
    this.endpointPath = endpointPath;
    this.manifest = currentManifest();
    if (manifestChanged) {
      this.scopeMarker = raw;
      pruneForeignMirrors();
      pruneForeignPending();
    }
    if (manifestChanged || endpointChanged) this.reconcileQueue(endpointPath);
    if (endpointChanged) this.replayCalled = false;
    return manifestChanged;
  },
  isPending(key) {
    return key in readPending();
  },
  get(key, fallback) {
    const raw = readSession(key);
    return raw === null ? fallback : deserialize(raw, fallback);
  },
  set(key, value, opts = {}) {
    this.syncScope();
    if (opts.mirror === "session") writeSession(key, serialize(value));
    const seq = (this._seq[key] || 0) + 1;
    this._seq[key] = seq;
    this.persist(key, value, seq);
  },
  mirroredEntries() {
    const entries = {};
    for (const { key, token, raw } of storageEntries()) {
      if (tokenForKey(key) !== token) continue;
      let value;
      try {
        value = JSON.parse(raw);
      } catch {
        value = raw;
      }
      entries[key] = { token, value };
    }
    return entries;
  },
  // Runs once per full document load. The dead render has just read the
  // authoritative stores, so only still-pending mirrored values remain newer.
  prime() {
    const pending = readPending();
    const stale = storageEntries().filter(({ key, token }) => tokenForKey(key) === token && !(key in pending)).map(({ storageName }) => storageName);
    try {
      stale.forEach((storageName) => sessionStorage.removeItem(storageName));
    } catch {
    }
  },
  connectParams() {
    this.connectParamsCalled = true;
    this.syncScope();
    if (!this.primed) {
      this.prime();
      this.primed = true;
    }
    return {
      backpex_prefs: {
        version: WIRE_VERSION,
        values: { ...this.mirroredEntries(), ...readPending() }
      }
    };
  },
  replayPending() {
    if (this.replayCalled) return;
    this.replayCalled = true;
    for (const [key, entry] of Object.entries(readPending())) {
      this.persist(key, entry.value, this._seq[key]);
    }
  },
  persist(key, value, seq) {
    const endpointPath = currentEndpointPath();
    if (!endpointPath) {
      console.warn(
        `BackpexPreferences: dropping the write to ${key} because there is no #${HOOK_ELEMENT_ID} element on the page to read the preferences endpoint from. Backpex.HTML.Layout.app_shell/1 renders it; a custom layout must render <.preferences_root socket={@socket} preferences_manifest={@preferences_manifest} /> itself. See the Backpex user-preferences guide.`
      );
      return;
    }
    if (!this.csrfToken) {
      console.warn("BackpexPreferences: CSRF token not found");
      return;
    }
    const token = markPending(key, value);
    const identity = queueIdentity(endpointPath, token, key);
    this._queued.delete(identity);
    this._queued.set(identity, { endpointPath, identity, key, seq, token, value });
    this.scheduleFlush();
  },
  reconcileQueue(endpointPath) {
    const compatible = /* @__PURE__ */ new Map();
    for (const entry of this._queued.values()) {
      if (!entry.token || tokenForKey(entry.key) !== entry.token) continue;
      const updated = {
        ...entry,
        endpointPath,
        identity: queueIdentity(endpointPath, entry.token, entry.key)
      };
      compatible.set(updated.identity, updated);
    }
    this._queued = compatible;
  },
  scheduleFlush() {
    if (this._flushScheduled || this._inFlight || this._queued.size === 0) return;
    this._flushScheduled = true;
    queueMicrotask(() => {
      this._flushScheduled = false;
      this.flush();
    });
  },
  flush() {
    if (this._inFlight || this._queued.size === 0) return;
    const batch = this.nextBatch();
    this._inFlight = batch;
    Promise.resolve().then(() => fetch(batch.endpointPath, {
      method: "POST",
      keepalive: batch.keepalive,
      headers: {
        "Content-Type": "application/json",
        "x-csrf-token": this.csrfToken
      },
      body: batch.body
    })).then((response) => this.handleResponse(response, batch)).catch((error) => {
      console.error("BackpexPreferences: failed to persist", error);
    }).finally(() => {
      this._inFlight = null;
      this.scheduleFlush();
    });
  },
  nextBatch() {
    const first = this._queued.values().next().value;
    const entries = [];
    let body = null;
    for (const entry of this._queued.values()) {
      if (entry.endpointPath !== first.endpointPath || entry.token !== first.token) continue;
      const nextEntries = [...entries, entry];
      const nextBody = requestBody(nextEntries);
      if (entries.length > 0 && byteLength(nextBody) > KEEPALIVE_MAX_BYTES) break;
      entries.push(entry);
      body = nextBody;
      if (byteLength(body) > KEEPALIVE_MAX_BYTES) break;
    }
    entries.forEach(({ identity }) => this._queued.delete(identity));
    return {
      body,
      endpointPath: first.endpointPath,
      entries,
      keepalive: byteLength(body) <= KEEPALIVE_MAX_BYTES
    };
  },
  async handleResponse(response, batch) {
    if (response.redirected) {
      this.logUnconfirmedResponse(response, batch);
      return;
    }
    if (response.status === 422) {
      const body = await responseJSON(response);
      this.handleRejectedBatch(batch, body?.error?.key);
      return;
    }
    if (response.status === 200) {
      const body = await responseJSON(response);
      if (body?.ok === true) {
        batch.entries.forEach((entry) => this.acknowledge(entry));
        return;
      }
      if (body?.ok === false) {
        this.handleRejectedBatch(batch, body?.error?.key);
        return;
      }
    }
    this.logUnconfirmedResponse(response, batch);
  },
  logUnconfirmedResponse(response, batch) {
    const keys = batch.entries.map(({ key }) => key).join(", ");
    const reason = response.redirected ? "redirected response" : `HTTP ${response.status}`;
    console.error(
      `BackpexPreferences: error persisting ${keys} (${reason}); leaving them pending`
    );
  },
  handleRejectedBatch(batch, failedKey) {
    const failedEntry = batch.entries.find(({ key }) => key === failedKey);
    if (typeof failedKey !== "string" || !failedEntry) {
      batch.entries.forEach((entry) => this.acknowledge(entry));
      return;
    }
    const survivors = [];
    for (const entry of batch.entries) {
      if (entry.key === failedKey) {
        this.acknowledge(entry);
      } else if (this.currentEntry(entry)) {
        const endpointPath = entry.token ? this.endpointPath : entry.endpointPath;
        if (!endpointPath) continue;
        const identity = queueIdentity(endpointPath, entry.token, entry.key);
        if (!this._queued.has(identity)) {
          survivors.push({ ...entry, endpointPath, identity });
        }
      }
    }
    this._queued = new Map([
      ...survivors.map((entry) => [entry.identity, entry]),
      ...this._queued
    ]);
  },
  currentEntry(entry) {
    return this._seq[entry.key] === entry.seq && tokenForKey(entry.key) === entry.token;
  },
  acknowledge(entry) {
    if (this.currentEntry(entry)) clearPending(entry.key, entry.value, entry.token);
  }
};
var BackpexPreferencesHook = {
  mounted() {
    BackpexPreferences.init(this.el.dataset.preferencesPath);
    BackpexPreferences.replayPending();
    this.handleEvent("backpex:set_preference", ({ key, value, mirror }) => {
      BackpexPreferences.set(key, value, { mirror });
    });
    if (!BackpexPreferences.connectParamsCalled) {
      console.warn(
        "BackpexPreferences: LiveSocket params are not wired up. Pass `params: backpexParams({ _csrf_token: csrfToken })` to your LiveSocket so preferences survive live navigation. See the Backpex installation guide."
      );
    }
  },
  updated() {
    BackpexPreferences.init(this.el.dataset.preferencesPath);
    BackpexPreferences.replayPending();
  }
};
function backpexParams(params = {}) {
  return () => ({ ...params, ...BackpexPreferences.connectParams() });
}
var preferences_default = BackpexPreferencesHook;

// js/hooks/_sidebar.js
var sidebar_default = {
  FOCUSABLE_SELECTOR: 'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])',
  mounted() {
    BackpexPreferences.syncScope();
    this.preferenceScopeMarker = BackpexPreferences.scopeMarker;
    this.sidebar = document.getElementById("backpex-sidebar");
    this.overlay = document.getElementById("backpex-sidebar-overlay");
    this.main = document.getElementById("backpex-main");
    this.toggleBtn = document.getElementById("backpex-sidebar-toggle");
    if (!this.sidebar || !this.toggleBtn) return;
    this.mobileOpen = false;
    this.desktopOpen = BackpexPreferences.get(
      "global.sidebar_open",
      this.el.dataset.sidebarOpen === "true"
    );
    this.serverOpen = this.el.dataset.sidebarOpen === "true";
    this.previousFocus = null;
    const breakpoint = getComputedStyle(document.documentElement).getPropertyValue("--breakpoint-lg").trim() || "64rem";
    this.mediaQuery = window.matchMedia(`(min-width: ${breakpoint})`);
    this.applyState();
    this.releaseTransitions();
    this._onToggleClick = () => this.handleToggle();
    this._onOverlayClick = () => this.closeMobile();
    this._onMediaChange = (e) => this.handleResize(e);
    this._onKeydown = (e) => this.handleKeydown(e);
    this.toggleBtn.addEventListener("click", this._onToggleClick);
    this.overlay.addEventListener("click", this._onOverlayClick);
    this.mediaQuery.addEventListener("change", this._onMediaChange);
    document.addEventListener("keydown", this._onKeydown);
  },
  updated() {
    if (!this.sidebar || !this.toggleBtn) return;
    BackpexPreferences.syncScope();
    const preferenceScopeMarker = BackpexPreferences.scopeMarker;
    const scopeChanged = this.preferenceScopeMarker !== preferenceScopeMarker;
    this.preferenceScopeMarker = preferenceScopeMarker;
    const serverOpen = this.el.dataset.sidebarOpen === "true";
    if (scopeChanged) {
      this.serverOpen = serverOpen;
      this.desktopOpen = BackpexPreferences.get("global.sidebar_open", serverOpen);
      this.mobileOpen = false;
      this.previousFocus = null;
    } else if (serverOpen !== this.serverOpen) {
      this.serverOpen = serverOpen;
      if (!BackpexPreferences.isPending("global.sidebar_open")) this.desktopOpen = serverOpen;
    }
    this.applyState();
    this.releaseTransitions();
  },
  destroyed() {
    this.toggleBtn?.removeEventListener("click", this._onToggleClick);
    this.overlay?.removeEventListener("click", this._onOverlayClick);
    this.mediaQuery?.removeEventListener("change", this._onMediaChange);
    document.removeEventListener("keydown", this._onKeydown);
    this.main?.removeAttribute("inert");
  },
  // `data-suppress-transition` is server-rendered so the correction applyState()
  // may have just made — the mirror disagreeing with a dead render one write
  // behind — snaps instead of animating. Releasing it in the same style-change
  // event that applies that correction defeats it: a transition starts from the
  // *after-change* style, so the suppressed before-change style buys nothing and
  // the sidebar slides for 300ms instead. Force the corrected state through a
  // style recalculation while still suppressed, so it becomes the before-change
  // style, then release against an unchanged value.
  //
  // Deliberately synchronous rather than requestAnimationFrame: rAF never fires
  // in a background tab, which would strand the guard and leave the sidebar
  // unable to animate for the rest of the page load.
  releaseTransitions() {
    if (!this.sidebar.hasAttribute("data-suppress-transition") && !this.main.hasAttribute("data-suppress-transition")) return;
    this.sidebar.getBoundingClientRect();
    this.main.getBoundingClientRect();
    this.sidebar.removeAttribute("data-suppress-transition");
    this.main.removeAttribute("data-suppress-transition");
  },
  isDesktop() {
    return this.mediaQuery.matches;
  },
  handleToggle() {
    if (this.isDesktop()) {
      this.desktopOpen = !this.desktopOpen;
      BackpexPreferences.set("global.sidebar_open", this.desktopOpen, { mirror: "session" });
    } else {
      if (!this.mobileOpen) this.previousFocus = document.activeElement;
      this.mobileOpen = !this.mobileOpen;
    }
    this.applyState();
    if (!this.isDesktop() && this.mobileOpen) this.focusFirstInSidebar();
  },
  closeMobile() {
    const wasOpen = this.mobileOpen;
    this.mobileOpen = false;
    this.applyState();
    if (wasOpen) this.restorePreviousFocus();
  },
  handleResize(event) {
    if (event.matches) {
      this.mobileOpen = false;
      this.previousFocus = null;
    }
    this.applyState();
  },
  handleKeydown(event) {
    if (!this.mobileOpen || this.isDesktop()) return;
    if (event.key === "Escape") {
      this.closeMobile();
      return;
    }
    if (event.key === "Tab") this.trapTab(event);
  },
  trapTab(event) {
    const focusable = this.visibleFocusable();
    if (focusable.length === 0) {
      event.preventDefault();
      return;
    }
    const first = focusable[0];
    const last = focusable[focusable.length - 1];
    const active = document.activeElement;
    if (event.shiftKey && (active === first || !this.sidebar.contains(active))) {
      event.preventDefault();
      last.focus();
    } else if (!event.shiftKey && active === last) {
      event.preventDefault();
      first.focus();
    }
  },
  // Focusable descendants that are actually rendered. Links inside a
  // collapsed section are display:none (offsetParent === null); leaving
  // them in would anchor the trap's first/last on an unfocusable element
  // and let Tab escape the modal drawer. No focusable inside the sidebar
  // is position:fixed, so a null offsetParent reliably means hidden here.
  visibleFocusable() {
    return Array.from(this.sidebar.querySelectorAll(this.FOCUSABLE_SELECTOR)).filter((el) => el.offsetParent !== null);
  },
  focusFirstInSidebar() {
    const focusable = this.visibleFocusable()[0];
    if (focusable) focusable.focus();
  },
  restorePreviousFocus() {
    if (this.previousFocus && document.contains(this.previousFocus)) {
      this.previousFocus.focus();
    }
    this.previousFocus = null;
  },
  applyState() {
    const isDesktop = this.isDesktop();
    const sidebarVisible = isDesktop ? this.desktopOpen : this.mobileOpen;
    this.sidebar.dataset.state = sidebarVisible ? "open" : "closed";
    this.sidebar.toggleAttribute("inert", !sidebarVisible);
    this.main.dataset.shift = isDesktop && this.desktopOpen ? "on" : "off";
    this.overlay.dataset.visible = !isDesktop && this.mobileOpen ? "on" : "off";
    this.toggleBtn.setAttribute("aria-expanded", sidebarVisible.toString());
    if (!isDesktop && this.mobileOpen) {
      this.sidebar.setAttribute("role", "dialog");
      this.sidebar.setAttribute("aria-modal", "true");
    } else {
      this.sidebar.removeAttribute("role");
      this.sidebar.removeAttribute("aria-modal");
    }
    this.main.toggleAttribute("inert", !isDesktop && this.mobileOpen);
  }
};

// js/hooks/_sidebar_sections.js
var SCROLL_STORAGE_KEY = "backpex.sidebar_scroll_top";
var sidebar_sections_default = {
  mounted() {
    BackpexPreferences.syncScope();
    this.preferenceScopeMarker = BackpexPreferences.scopeMarker;
    this._sectionHandlers = /* @__PURE__ */ new WeakMap();
    this._sectionStates = {};
    this._serverStates = {};
    this.initializeSections();
    this.applySectionStates();
    this.restoreScrollPosition();
  },
  updated() {
    BackpexPreferences.syncScope();
    const preferenceScopeMarker = BackpexPreferences.scopeMarker;
    if (this.preferenceScopeMarker !== preferenceScopeMarker) {
      this.preferenceScopeMarker = preferenceScopeMarker;
      this._sectionStates = {};
      this._serverStates = {};
    }
    this.initializeSections();
    this.applySectionStates();
  },
  destroyed() {
    this.menu?.removeEventListener("scroll", this._onScroll);
    const sections = this.el.querySelectorAll("[data-section-id]");
    sections.forEach((section) => {
      const toggle = section.querySelector("[data-menu-dropdown-toggle]");
      const handler = toggle && this._sectionHandlers.get(toggle);
      if (handler) {
        toggle.removeEventListener("click", handler);
        this._sectionHandlers.delete(toggle);
      }
    });
  },
  initializeSections() {
    const sections = this.el.querySelectorAll("[data-section-id]");
    sections.forEach((section) => {
      const toggle = section.querySelector("[data-menu-dropdown-toggle]");
      const content = section.querySelector("[data-menu-dropdown-content]");
      if (!toggle || !content) return;
      const id = section.dataset.sectionId;
      const key = `global.sidebar_section.${id}`;
      const serverOpen = section.dataset.sectionOpen === "true";
      if (!(id in this._sectionStates)) {
        this._sectionStates[id] = BackpexPreferences.get(key, serverOpen);
        this._serverStates[id] = serverOpen;
      } else if (this._serverStates[id] !== serverOpen) {
        this._serverStates[id] = serverOpen;
        if (!BackpexPreferences.isPending(key)) this._sectionStates[id] = serverOpen;
      }
      const previous = this._sectionHandlers.get(toggle);
      if (previous) toggle.removeEventListener("click", previous);
      const handler = (e) => this.handleSectionToggle(e);
      this._sectionHandlers.set(toggle, handler);
      toggle.addEventListener("click", handler);
    });
  },
  // Re-apply the authoritative client-side open/closed state to the DOM.
  // Called from updated() to overwrite whatever the server just rendered from
  // a potentially-stale session snapshot after a live_redirect.
  //
  // Deliberately does not touch `data-section-open`: that attribute is the
  // server's, and it is the baseline initializeSections() compares against.
  // Writing it here would make the hook compare against its own writes.
  applySectionStates() {
    for (const [id, open] of Object.entries(this._sectionStates)) {
      const section = this.el.querySelector(`[data-section-id="${id}"]`);
      if (!section) continue;
      const toggle = section.querySelector("[data-menu-dropdown-toggle]");
      const content = section.querySelector("[data-menu-dropdown-content]");
      if (!toggle || !content) continue;
      toggle.classList.toggle("menu-dropdown-show", open);
      toggle.setAttribute("aria-expanded", String(open));
      content.style.display = open ? "" : "none";
    }
  },
  restoreScrollPosition() {
    this.menu = this.el.querySelector("#backpex-sidebar-menu");
    if (!this.menu) return;
    const scrollTop = Number(readSession2(SCROLL_STORAGE_KEY));
    if (scrollTop > 0) this.menu.scrollTop = scrollTop;
    this._onScroll = () => writeSession2(SCROLL_STORAGE_KEY, String(this.menu.scrollTop));
    this.menu.addEventListener("scroll", this._onScroll, { passive: true });
  },
  handleSectionToggle(event) {
    const section = event.currentTarget.closest("[data-section-id]");
    const sectionId = section.dataset.sectionId;
    const toggle = section.querySelector("[data-menu-dropdown-toggle]");
    const content = section.querySelector("[data-menu-dropdown-content]");
    toggle.classList.toggle("menu-dropdown-show");
    content.style.display = content.style.display === "none" ? "block" : "none";
    const isNowOpen = toggle.classList.contains("menu-dropdown-show");
    toggle.setAttribute("aria-expanded", isNowOpen.toString());
    this._sectionStates[sectionId] = isNowOpen;
    BackpexPreferences.set(
      `global.sidebar_section.${sectionId}`,
      isNowOpen,
      { mirror: "session" }
    );
  }
};
function readSession2(key) {
  try {
    return sessionStorage.getItem(key);
  } catch {
    return null;
  }
}
function writeSession2(key, value) {
  try {
    sessionStorage.setItem(key, value);
  } catch {
  }
}

// js/hooks/_sticky_actions.js
var sticky_actions_default = {
  mounted() {
    this.observer = new IntersectionObserver(
      ([entry]) => {
        this.stuck = entry.intersectionRatio < 1;
        this.toggleStuckAttribute();
      },
      { threshold: [1], root: this.el.closest(".overflow-x-auto") }
    );
    this.observer.observe(this.el);
  },
  updated() {
    this.toggleStuckAttribute();
  },
  destroyed() {
    this.observer.disconnect();
  },
  toggleStuckAttribute() {
    this.el.querySelector(".sticky")?.toggleAttribute("stuck", this.stuck === true);
  }
};

// js/hooks/_theme_selector.js
var theme_selector_default = {
  mounted() {
    BackpexPreferences.syncScope();
    this.preferenceScopeMarker = BackpexPreferences.scopeMarker;
    this.boundHandleThemeChange = this.handleThemeChange.bind(this);
    this.el.addEventListener("change", this.boundHandleThemeChange);
    this.applyRenderedTheme();
  },
  updated() {
    BackpexPreferences.syncScope();
    const preferenceScopeMarker = BackpexPreferences.scopeMarker;
    if (this.preferenceScopeMarker !== preferenceScopeMarker) {
      this.preferenceScopeMarker = preferenceScopeMarker;
      this.applyRenderedTheme();
    }
  },
  applyRenderedTheme() {
    const selectedTheme = this.el.querySelector('input[name="theme-selector"]:checked');
    if (!selectedTheme) return;
    const theme = BackpexPreferences.get("global.theme", selectedTheme.value);
    const mirroredTheme = Array.from(this.el.querySelectorAll('input[name="theme-selector"]')).find((input) => input.value === theme);
    if (mirroredTheme) mirroredTheme.checked = true;
    document.documentElement.setAttribute("data-theme", theme);
  },
  handleThemeChange() {
    const selectedTheme = this.el.querySelector(
      'input[name="theme-selector"]:checked'
    );
    if (selectedTheme) {
      document.documentElement.setAttribute("data-theme", selectedTheme.value);
      BackpexPreferences.set("global.theme", selectedTheme.value, { mirror: "session" });
    }
  },
  destroyed() {
    this.el.removeEventListener("change", this.boundHandleThemeChange);
  }
};

// js/hooks/_tooltip.js
var tooltip_default = {
  mounted() {
    this.tooltip = null;
    this.controller = new AbortController();
    const signal = this.controller.signal;
    this.el.addEventListener("mouseenter", () => {
      const text = this.el.getAttribute("data-tooltip");
      if (!text) return;
      this.tooltip = document.createElement("div");
      this.tooltip.innerText = text;
      this.tooltip.className = `
        fixed z-50 -translate-x-1/2 px-2 py-1 bg-neutral rounded-field
        text-neutral-content text-sm shadow-sm whitespace-nowrap
        before:content-['']
        before:absolute before:w-0 before:h-0 before:left-1/2 before:-translate-x-1/2 before:top-full
        before:border-l-4 before:border-r-4 before:border-t-4 before:border-transparent before:border-t-neutral
      `;
      document.body.appendChild(this.tooltip);
      this.updateTooltipPosition();
    }, { signal });
    this.el.addEventListener("mouseleave", () => this.removeTooltip(), { signal });
    this.el.addEventListener("click", () => this.removeTooltip(), { signal });
    window.addEventListener("scroll", () => {
      this.updateTooltipPosition();
    }, { signal });
  },
  destroyed() {
    this.controller.abort();
    this.removeTooltip();
  },
  removeTooltip() {
    if (this.tooltip) {
      this.tooltip.remove();
      this.tooltip = null;
    }
  },
  updateTooltipPosition() {
    if (!this.tooltip) return;
    const rect = this.el.getBoundingClientRect();
    this.tooltip.style.left = `${rect.left + rect.width / 2}px`;
    this.tooltip.style.top = `${rect.top - this.tooltip.offsetHeight - 6}px`;
  }
};

// ../node_modules/imask/esm/core/utils.js
function isString(str) {
  return typeof str === "string" || str instanceof String;
}
function isObject(obj) {
  var _obj$constructor;
  return typeof obj === "object" && obj != null && (obj == null || (_obj$constructor = obj.constructor) == null ? void 0 : _obj$constructor.name) === "Object";
}
function pick(obj, keys) {
  if (Array.isArray(keys)) return pick(obj, (_, k) => keys.includes(k));
  return Object.entries(obj).reduce((acc, _ref) => {
    let [k, v] = _ref;
    if (keys(v, k)) acc[k] = v;
    return acc;
  }, {});
}
var DIRECTION = {
  NONE: "NONE",
  LEFT: "LEFT",
  FORCE_LEFT: "FORCE_LEFT",
  RIGHT: "RIGHT",
  FORCE_RIGHT: "FORCE_RIGHT"
};
function forceDirection(direction) {
  switch (direction) {
    case DIRECTION.LEFT:
      return DIRECTION.FORCE_LEFT;
    case DIRECTION.RIGHT:
      return DIRECTION.FORCE_RIGHT;
    default:
      return direction;
  }
}
function escapeRegExp(str) {
  return str.replace(/([.*+?^=!:${}()|[\]/\\])/g, "\\$1");
}
function objectIncludes(b, a) {
  if (a === b) return true;
  const arrA = Array.isArray(a), arrB = Array.isArray(b);
  let i;
  if (arrA && arrB) {
    if (a.length != b.length) return false;
    for (i = 0; i < a.length; i++) if (!objectIncludes(a[i], b[i])) return false;
    return true;
  }
  if (arrA != arrB) return false;
  if (a && b && typeof a === "object" && typeof b === "object") {
    const dateA = a instanceof Date, dateB = b instanceof Date;
    if (dateA && dateB) return a.getTime() == b.getTime();
    if (dateA != dateB) return false;
    const regexpA = a instanceof RegExp, regexpB = b instanceof RegExp;
    if (regexpA && regexpB) return a.toString() == b.toString();
    if (regexpA != regexpB) return false;
    const keys = Object.keys(a);
    for (i = 0; i < keys.length; i++) if (!Object.prototype.hasOwnProperty.call(b, keys[i])) return false;
    for (i = 0; i < keys.length; i++) if (!objectIncludes(b[keys[i]], a[keys[i]])) return false;
    return true;
  } else if (a && b && typeof a === "function" && typeof b === "function") {
    return a.toString() === b.toString();
  }
  return false;
}

// ../node_modules/imask/esm/core/action-details.js
var ActionDetails = class {
  /** Current input value */
  /** Current cursor position */
  /** Old input value */
  /** Old selection */
  constructor(opts) {
    Object.assign(this, opts);
    while (this.value.slice(0, this.startChangePos) !== this.oldValue.slice(0, this.startChangePos)) {
      --this.oldSelection.start;
    }
    if (this.insertedCount) {
      while (this.value.slice(this.cursorPos) !== this.oldValue.slice(this.oldSelection.end)) {
        if (this.value.length - this.cursorPos < this.oldValue.length - this.oldSelection.end) ++this.oldSelection.end;
        else ++this.cursorPos;
      }
    }
  }
  /** Start changing position */
  get startChangePos() {
    return Math.min(this.cursorPos, this.oldSelection.start);
  }
  /** Inserted symbols count */
  get insertedCount() {
    return this.cursorPos - this.startChangePos;
  }
  /** Inserted symbols */
  get inserted() {
    return this.value.substr(this.startChangePos, this.insertedCount);
  }
  /** Removed symbols count */
  get removedCount() {
    return Math.max(this.oldSelection.end - this.startChangePos || // for Delete
    this.oldValue.length - this.value.length, 0);
  }
  /** Removed symbols */
  get removed() {
    return this.oldValue.substr(this.startChangePos, this.removedCount);
  }
  /** Unchanged head symbols */
  get head() {
    return this.value.substring(0, this.startChangePos);
  }
  /** Unchanged tail symbols */
  get tail() {
    return this.value.substring(this.startChangePos + this.insertedCount);
  }
  /** Remove direction */
  get removeDirection() {
    if (!this.removedCount || this.insertedCount) return DIRECTION.NONE;
    return (this.oldSelection.end === this.cursorPos || this.oldSelection.start === this.cursorPos) && // if not range removed (event with backspace)
    this.oldSelection.end === this.oldSelection.start ? DIRECTION.RIGHT : DIRECTION.LEFT;
  }
};

// ../node_modules/imask/esm/core/holder.js
function IMask(el, opts) {
  return new IMask.InputMask(el, opts);
}

// ../node_modules/imask/esm/masked/factory.js
function maskedClass(mask) {
  if (mask == null) throw new Error("mask property should be defined");
  if (mask instanceof RegExp) return IMask.MaskedRegExp;
  if (isString(mask)) return IMask.MaskedPattern;
  if (mask === Date) return IMask.MaskedDate;
  if (mask === Number) return IMask.MaskedNumber;
  if (Array.isArray(mask) || mask === Array) return IMask.MaskedDynamic;
  if (IMask.Masked && mask.prototype instanceof IMask.Masked) return mask;
  if (IMask.Masked && mask instanceof IMask.Masked) return mask.constructor;
  if (mask instanceof Function) return IMask.MaskedFunction;
  console.warn("Mask not found for mask", mask);
  return IMask.Masked;
}
function normalizeOpts(opts) {
  if (!opts) throw new Error("Options in not defined");
  if (IMask.Masked) {
    if (opts.prototype instanceof IMask.Masked) return {
      mask: opts
    };
    const {
      mask = void 0,
      ...instanceOpts
    } = opts instanceof IMask.Masked ? {
      mask: opts
    } : isObject(opts) && opts.mask instanceof IMask.Masked ? opts : {};
    if (mask) {
      const _mask = mask.mask;
      return {
        ...pick(mask, (_, k) => !k.startsWith("_")),
        mask: mask.constructor,
        _mask,
        ...instanceOpts
      };
    }
  }
  if (!isObject(opts)) return {
    mask: opts
  };
  return {
    ...opts
  };
}
function createMask(opts) {
  if (IMask.Masked && opts instanceof IMask.Masked) return opts;
  const nOpts = normalizeOpts(opts);
  const MaskedClass = maskedClass(nOpts.mask);
  if (!MaskedClass) throw new Error("Masked class is not found for provided mask " + nOpts.mask + ", appropriate module needs to be imported manually before creating mask.");
  if (nOpts.mask === MaskedClass) delete nOpts.mask;
  if (nOpts._mask) {
    nOpts.mask = nOpts._mask;
    delete nOpts._mask;
  }
  return new MaskedClass(nOpts);
}
IMask.createMask = createMask;

// ../node_modules/imask/esm/controls/mask-element.js
var MaskElement = class {
  /** */
  /** */
  /** */
  /** Safely returns selection start */
  get selectionStart() {
    let start;
    try {
      start = this._unsafeSelectionStart;
    } catch {
    }
    return start != null ? start : this.value.length;
  }
  /** Safely returns selection end */
  get selectionEnd() {
    let end;
    try {
      end = this._unsafeSelectionEnd;
    } catch {
    }
    return end != null ? end : this.value.length;
  }
  /** Safely sets element selection */
  select(start, end) {
    if (start == null || end == null || start === this.selectionStart && end === this.selectionEnd) return;
    try {
      this._unsafeSelect(start, end);
    } catch {
    }
  }
  /** */
  get isActive() {
    return false;
  }
  /** */
  /** */
  /** */
};
IMask.MaskElement = MaskElement;

// ../node_modules/imask/esm/controls/html-mask-element.js
var KEY_Z = 90;
var KEY_Y = 89;
var HTMLMaskElement = class extends MaskElement {
  /** HTMLElement to use mask on */
  constructor(input) {
    super();
    this.input = input;
    this._onKeydown = this._onKeydown.bind(this);
    this._onInput = this._onInput.bind(this);
    this._onBeforeinput = this._onBeforeinput.bind(this);
    this._onCompositionEnd = this._onCompositionEnd.bind(this);
  }
  get rootElement() {
    var _this$input$getRootNo, _this$input$getRootNo2, _this$input;
    return (_this$input$getRootNo = (_this$input$getRootNo2 = (_this$input = this.input).getRootNode) == null ? void 0 : _this$input$getRootNo2.call(_this$input)) != null ? _this$input$getRootNo : document;
  }
  /** Is element in focus */
  get isActive() {
    return this.input === this.rootElement.activeElement;
  }
  /** Binds HTMLElement events to mask internal events */
  bindEvents(handlers) {
    this.input.addEventListener("keydown", this._onKeydown);
    this.input.addEventListener("input", this._onInput);
    this.input.addEventListener("beforeinput", this._onBeforeinput);
    this.input.addEventListener("compositionend", this._onCompositionEnd);
    this.input.addEventListener("drop", handlers.drop);
    this.input.addEventListener("click", handlers.click);
    this.input.addEventListener("focus", handlers.focus);
    this.input.addEventListener("blur", handlers.commit);
    this._handlers = handlers;
  }
  _onKeydown(e) {
    if (this._handlers.redo && (e.keyCode === KEY_Z && e.shiftKey && (e.metaKey || e.ctrlKey) || e.keyCode === KEY_Y && e.ctrlKey)) {
      e.preventDefault();
      return this._handlers.redo(e);
    }
    if (this._handlers.undo && e.keyCode === KEY_Z && (e.metaKey || e.ctrlKey)) {
      e.preventDefault();
      return this._handlers.undo(e);
    }
    if (!e.isComposing) this._handlers.selectionChange(e);
  }
  _onBeforeinput(e) {
    if (e.inputType === "historyUndo" && this._handlers.undo) {
      e.preventDefault();
      return this._handlers.undo(e);
    }
    if (e.inputType === "historyRedo" && this._handlers.redo) {
      e.preventDefault();
      return this._handlers.redo(e);
    }
  }
  _onCompositionEnd(e) {
    this._handlers.input(e);
  }
  _onInput(e) {
    if (!e.isComposing) this._handlers.input(e);
  }
  /** Unbinds HTMLElement events to mask internal events */
  unbindEvents() {
    this.input.removeEventListener("keydown", this._onKeydown);
    this.input.removeEventListener("input", this._onInput);
    this.input.removeEventListener("beforeinput", this._onBeforeinput);
    this.input.removeEventListener("compositionend", this._onCompositionEnd);
    this.input.removeEventListener("drop", this._handlers.drop);
    this.input.removeEventListener("click", this._handlers.click);
    this.input.removeEventListener("focus", this._handlers.focus);
    this.input.removeEventListener("blur", this._handlers.commit);
    this._handlers = {};
  }
};
IMask.HTMLMaskElement = HTMLMaskElement;

// ../node_modules/imask/esm/controls/html-input-mask-element.js
var HTMLInputMaskElement = class extends HTMLMaskElement {
  /** InputElement to use mask on */
  constructor(input) {
    super(input);
    this.input = input;
  }
  /** Returns InputElement selection start */
  get _unsafeSelectionStart() {
    return this.input.selectionStart != null ? this.input.selectionStart : this.value.length;
  }
  /** Returns InputElement selection end */
  get _unsafeSelectionEnd() {
    return this.input.selectionEnd;
  }
  /** Sets InputElement selection */
  _unsafeSelect(start, end) {
    this.input.setSelectionRange(start, end);
  }
  get value() {
    return this.input.value;
  }
  set value(value) {
    this.input.value = value;
  }
};
IMask.HTMLMaskElement = HTMLMaskElement;

// ../node_modules/imask/esm/controls/html-contenteditable-mask-element.js
var HTMLContenteditableMaskElement = class extends HTMLMaskElement {
  /** Returns HTMLElement selection start */
  get _unsafeSelectionStart() {
    const root = this.rootElement;
    const selection = root.getSelection && root.getSelection();
    const anchorOffset = selection && selection.anchorOffset;
    const focusOffset = selection && selection.focusOffset;
    if (focusOffset == null || anchorOffset == null || anchorOffset < focusOffset) {
      return anchorOffset;
    }
    return focusOffset;
  }
  /** Returns HTMLElement selection end */
  get _unsafeSelectionEnd() {
    const root = this.rootElement;
    const selection = root.getSelection && root.getSelection();
    const anchorOffset = selection && selection.anchorOffset;
    const focusOffset = selection && selection.focusOffset;
    if (focusOffset == null || anchorOffset == null || anchorOffset > focusOffset) {
      return anchorOffset;
    }
    return focusOffset;
  }
  /** Sets HTMLElement selection */
  _unsafeSelect(start, end) {
    if (!this.rootElement.createRange) return;
    const range = this.rootElement.createRange();
    range.setStart(this.input.firstChild || this.input, start);
    range.setEnd(this.input.lastChild || this.input, end);
    const root = this.rootElement;
    const selection = root.getSelection && root.getSelection();
    if (selection) {
      selection.removeAllRanges();
      selection.addRange(range);
    }
  }
  /** HTMLElement value */
  get value() {
    return this.input.textContent || "";
  }
  set value(value) {
    this.input.textContent = value;
  }
};
IMask.HTMLContenteditableMaskElement = HTMLContenteditableMaskElement;

// ../node_modules/imask/esm/controls/input-history.js
var InputHistory = class _InputHistory {
  constructor() {
    this.states = [];
    this.currentIndex = 0;
  }
  get currentState() {
    return this.states[this.currentIndex];
  }
  get isEmpty() {
    return this.states.length === 0;
  }
  push(state) {
    if (this.currentIndex < this.states.length - 1) this.states.length = this.currentIndex + 1;
    this.states.push(state);
    if (this.states.length > _InputHistory.MAX_LENGTH) this.states.shift();
    this.currentIndex = this.states.length - 1;
  }
  go(steps) {
    this.currentIndex = Math.min(Math.max(this.currentIndex + steps, 0), this.states.length - 1);
    return this.currentState;
  }
  undo() {
    return this.go(-1);
  }
  redo() {
    return this.go(1);
  }
  clear() {
    this.states.length = 0;
    this.currentIndex = 0;
  }
};
InputHistory.MAX_LENGTH = 100;

// ../node_modules/imask/esm/controls/input.js
var InputMask = class {
  /**
    View element
  */
  /** Internal {@link Masked} model */
  constructor(el, opts) {
    this.el = el instanceof MaskElement ? el : el.isContentEditable && el.tagName !== "INPUT" && el.tagName !== "TEXTAREA" ? new HTMLContenteditableMaskElement(el) : new HTMLInputMaskElement(el);
    this.masked = createMask(opts);
    this._listeners = {};
    this._value = "";
    this._unmaskedValue = "";
    this._rawInputValue = "";
    this.history = new InputHistory();
    this._saveSelection = this._saveSelection.bind(this);
    this._onInput = this._onInput.bind(this);
    this._onChange = this._onChange.bind(this);
    this._onDrop = this._onDrop.bind(this);
    this._onFocus = this._onFocus.bind(this);
    this._onClick = this._onClick.bind(this);
    this._onUndo = this._onUndo.bind(this);
    this._onRedo = this._onRedo.bind(this);
    this.alignCursor = this.alignCursor.bind(this);
    this.alignCursorFriendly = this.alignCursorFriendly.bind(this);
    this._bindEvents();
    this.updateValue();
    this._onChange();
  }
  maskEquals(mask) {
    var _this$masked;
    return mask == null || ((_this$masked = this.masked) == null ? void 0 : _this$masked.maskEquals(mask));
  }
  /** Masked */
  get mask() {
    return this.masked.mask;
  }
  set mask(mask) {
    if (this.maskEquals(mask)) return;
    if (!(mask instanceof IMask.Masked) && this.masked.constructor === maskedClass(mask)) {
      this.masked.updateOptions({
        mask
      });
      return;
    }
    const masked = mask instanceof IMask.Masked ? mask : createMask({
      mask
    });
    masked.unmaskedValue = this.masked.unmaskedValue;
    this.masked = masked;
  }
  /** Raw value */
  get value() {
    return this._value;
  }
  set value(str) {
    if (this.value === str) return;
    this.masked.value = str;
    this.updateControl("auto");
  }
  /** Unmasked value */
  get unmaskedValue() {
    return this._unmaskedValue;
  }
  set unmaskedValue(str) {
    if (this.unmaskedValue === str) return;
    this.masked.unmaskedValue = str;
    this.updateControl("auto");
  }
  /** Raw input value */
  get rawInputValue() {
    return this._rawInputValue;
  }
  set rawInputValue(str) {
    if (this.rawInputValue === str) return;
    this.masked.rawInputValue = str;
    this.updateControl();
    this.alignCursor();
  }
  /** Typed unmasked value */
  get typedValue() {
    return this.masked.typedValue;
  }
  set typedValue(val) {
    if (this.masked.typedValueEquals(val)) return;
    this.masked.typedValue = val;
    this.updateControl("auto");
  }
  /** Display value */
  get displayValue() {
    return this.masked.displayValue;
  }
  /** Starts listening to element events */
  _bindEvents() {
    this.el.bindEvents({
      selectionChange: this._saveSelection,
      input: this._onInput,
      drop: this._onDrop,
      click: this._onClick,
      focus: this._onFocus,
      commit: this._onChange,
      undo: this._onUndo,
      redo: this._onRedo
    });
  }
  /** Stops listening to element events */
  _unbindEvents() {
    if (this.el) this.el.unbindEvents();
  }
  /** Fires custom event */
  _fireEvent(ev, e) {
    const listeners = this._listeners[ev];
    if (!listeners) return;
    listeners.forEach((l) => l(e));
  }
  /** Current selection start */
  get selectionStart() {
    return this._cursorChanging ? this._changingCursorPos : this.el.selectionStart;
  }
  /** Current cursor position */
  get cursorPos() {
    return this._cursorChanging ? this._changingCursorPos : this.el.selectionEnd;
  }
  set cursorPos(pos) {
    if (!this.el || !this.el.isActive) return;
    this.el.select(pos, pos);
    this._saveSelection();
  }
  /** Stores current selection */
  _saveSelection() {
    if (this.displayValue !== this.el.value) {
      console.warn("Element value was changed outside of mask. Syncronize mask using `mask.updateValue()` to work properly.");
    }
    this._selection = {
      start: this.selectionStart,
      end: this.cursorPos
    };
  }
  /** Syncronizes model value from view */
  updateValue() {
    this.masked.value = this.el.value;
    this._value = this.masked.value;
    this._unmaskedValue = this.masked.unmaskedValue;
    this._rawInputValue = this.masked.rawInputValue;
  }
  /** Syncronizes view from model value, fires change events */
  updateControl(cursorPos) {
    const newUnmaskedValue = this.masked.unmaskedValue;
    const newValue = this.masked.value;
    const newRawInputValue = this.masked.rawInputValue;
    const newDisplayValue = this.displayValue;
    const isChanged = this.unmaskedValue !== newUnmaskedValue || this.value !== newValue || this._rawInputValue !== newRawInputValue;
    this._unmaskedValue = newUnmaskedValue;
    this._value = newValue;
    this._rawInputValue = newRawInputValue;
    if (this.el.value !== newDisplayValue) this.el.value = newDisplayValue;
    if (cursorPos === "auto") this.alignCursor();
    else if (cursorPos != null) this.cursorPos = cursorPos;
    if (isChanged) this._fireChangeEvents();
    if (!this._historyChanging && (isChanged || this.history.isEmpty)) this.history.push({
      unmaskedValue: newUnmaskedValue,
      selection: {
        start: this.selectionStart,
        end: this.cursorPos
      }
    });
  }
  /** Updates options with deep equal check, recreates {@link Masked} model if mask type changes */
  updateOptions(opts) {
    const {
      mask,
      ...restOpts
    } = opts;
    const updateMask = !this.maskEquals(mask);
    const updateOpts = this.masked.optionsIsChanged(restOpts);
    if (updateMask) this.mask = mask;
    if (updateOpts) this.masked.updateOptions(restOpts);
    if (updateMask || updateOpts) this.updateControl();
  }
  /** Updates cursor */
  updateCursor(cursorPos) {
    if (cursorPos == null) return;
    this.cursorPos = cursorPos;
    this._delayUpdateCursor(cursorPos);
  }
  /** Delays cursor update to support mobile browsers */
  _delayUpdateCursor(cursorPos) {
    this._abortUpdateCursor();
    this._changingCursorPos = cursorPos;
    this._cursorChanging = setTimeout(() => {
      if (!this.el) return;
      this.cursorPos = this._changingCursorPos;
      this._abortUpdateCursor();
    }, 10);
  }
  /** Fires custom events */
  _fireChangeEvents() {
    this._fireEvent("accept", this._inputEvent);
    if (this.masked.isComplete) this._fireEvent("complete", this._inputEvent);
  }
  /** Aborts delayed cursor update */
  _abortUpdateCursor() {
    if (this._cursorChanging) {
      clearTimeout(this._cursorChanging);
      delete this._cursorChanging;
    }
  }
  /** Aligns cursor to nearest available position */
  alignCursor() {
    this.cursorPos = this.masked.nearestInputPos(this.masked.nearestInputPos(this.cursorPos, DIRECTION.LEFT));
  }
  /** Aligns cursor only if selection is empty */
  alignCursorFriendly() {
    if (this.selectionStart !== this.cursorPos) return;
    this.alignCursor();
  }
  /** Adds listener on custom event */
  on(ev, handler) {
    if (!this._listeners[ev]) this._listeners[ev] = [];
    this._listeners[ev].push(handler);
    return this;
  }
  /** Removes custom event listener */
  off(ev, handler) {
    if (!this._listeners[ev]) return this;
    if (!handler) {
      delete this._listeners[ev];
      return this;
    }
    const hIndex = this._listeners[ev].indexOf(handler);
    if (hIndex >= 0) this._listeners[ev].splice(hIndex, 1);
    return this;
  }
  /** Handles view input event */
  _onInput(e) {
    this._inputEvent = e;
    this._abortUpdateCursor();
    const details = new ActionDetails({
      // new state
      value: this.el.value,
      cursorPos: this.cursorPos,
      // old state
      oldValue: this.displayValue,
      oldSelection: this._selection
    });
    const oldRawValue = this.masked.rawInputValue;
    const offset3 = this.masked.splice(details.startChangePos, details.removed.length, details.inserted, details.removeDirection, {
      input: true,
      raw: true
    }).offset;
    const removeDirection = oldRawValue === this.masked.rawInputValue ? details.removeDirection : DIRECTION.NONE;
    let cursorPos = this.masked.nearestInputPos(details.startChangePos + offset3, removeDirection);
    if (removeDirection !== DIRECTION.NONE) cursorPos = this.masked.nearestInputPos(cursorPos, DIRECTION.NONE);
    this.updateControl(cursorPos);
    delete this._inputEvent;
  }
  /** Handles view change event and commits model value */
  _onChange() {
    if (this.displayValue !== this.el.value) this.updateValue();
    this.masked.doCommit();
    this.updateControl();
    this._saveSelection();
  }
  /** Handles view drop event, prevents by default */
  _onDrop(ev) {
    ev.preventDefault();
    ev.stopPropagation();
  }
  /** Restore last selection on focus */
  _onFocus(ev) {
    this.alignCursorFriendly();
  }
  /** Restore last selection on focus */
  _onClick(ev) {
    this.alignCursorFriendly();
  }
  _onUndo() {
    this._applyHistoryState(this.history.undo());
  }
  _onRedo() {
    this._applyHistoryState(this.history.redo());
  }
  _applyHistoryState(state) {
    if (!state) return;
    this._historyChanging = true;
    this.unmaskedValue = state.unmaskedValue;
    this.el.select(state.selection.start, state.selection.end);
    this._saveSelection();
    this._historyChanging = false;
  }
  /** Unbind view events and removes element reference */
  destroy() {
    this._unbindEvents();
    this._listeners.length = 0;
    delete this.el;
  }
};
IMask.InputMask = InputMask;

// ../node_modules/imask/esm/core/change-details.js
var ChangeDetails = class _ChangeDetails {
  /** Inserted symbols */
  /** Additional offset if any changes occurred before tail */
  /** Raw inserted is used by dynamic mask */
  /** Can skip chars */
  static normalize(prep) {
    return Array.isArray(prep) ? prep : [prep, new _ChangeDetails()];
  }
  constructor(details) {
    Object.assign(this, {
      inserted: "",
      rawInserted: "",
      tailShift: 0,
      skip: false
    }, details);
  }
  /** Aggregate changes */
  aggregate(details) {
    this.inserted += details.inserted;
    this.rawInserted += details.rawInserted;
    this.tailShift += details.tailShift;
    this.skip = this.skip || details.skip;
    return this;
  }
  /** Total offset considering all changes */
  get offset() {
    return this.tailShift + this.inserted.length;
  }
  get consumed() {
    return Boolean(this.rawInserted) || this.skip;
  }
  equals(details) {
    return this.inserted === details.inserted && this.tailShift === details.tailShift && this.rawInserted === details.rawInserted && this.skip === details.skip;
  }
};
IMask.ChangeDetails = ChangeDetails;

// ../node_modules/imask/esm/core/continuous-tail-details.js
var ContinuousTailDetails = class {
  /** Tail value as string */
  /** Tail start position */
  /** Start position */
  constructor(value, from, stop) {
    if (value === void 0) {
      value = "";
    }
    if (from === void 0) {
      from = 0;
    }
    this.value = value;
    this.from = from;
    this.stop = stop;
  }
  toString() {
    return this.value;
  }
  extend(tail) {
    this.value += String(tail);
  }
  appendTo(masked) {
    return masked.append(this.toString(), {
      tail: true
    }).aggregate(masked._appendPlaceholder());
  }
  get state() {
    return {
      value: this.value,
      from: this.from,
      stop: this.stop
    };
  }
  set state(state) {
    Object.assign(this, state);
  }
  unshift(beforePos) {
    if (!this.value.length || beforePos != null && this.from >= beforePos) return "";
    const shiftChar = this.value[0];
    this.value = this.value.slice(1);
    return shiftChar;
  }
  shift() {
    if (!this.value.length) return "";
    const shiftChar = this.value[this.value.length - 1];
    this.value = this.value.slice(0, -1);
    return shiftChar;
  }
};

// ../node_modules/imask/esm/masked/base.js
var Masked = class _Masked {
  /** */
  /** */
  /** Transforms value before mask processing */
  /** Transforms each char before mask processing */
  /** Validates if value is acceptable */
  /** Does additional processing at the end of editing */
  /** Format typed value to string */
  /** Parse string to get typed value */
  /** Enable characters overwriting */
  /** */
  /** */
  /** */
  /** */
  constructor(opts) {
    this._value = "";
    this._update({
      ..._Masked.DEFAULTS,
      ...opts
    });
    this._initialized = true;
  }
  /** Sets and applies new options */
  updateOptions(opts) {
    if (!this.optionsIsChanged(opts)) return;
    this.withValueRefresh(this._update.bind(this, opts));
  }
  /** Sets new options */
  _update(opts) {
    Object.assign(this, opts);
  }
  /** Mask state */
  get state() {
    return {
      _value: this.value,
      _rawInputValue: this.rawInputValue
    };
  }
  set state(state) {
    this._value = state._value;
  }
  /** Resets value */
  reset() {
    this._value = "";
  }
  get value() {
    return this._value;
  }
  set value(value) {
    this.resolve(value, {
      input: true
    });
  }
  /** Resolve new value */
  resolve(value, flags) {
    if (flags === void 0) {
      flags = {
        input: true
      };
    }
    this.reset();
    this.append(value, flags, "");
    this.doCommit();
  }
  get unmaskedValue() {
    return this.value;
  }
  set unmaskedValue(value) {
    this.resolve(value, {});
  }
  get typedValue() {
    return this.parse ? this.parse(this.value, this) : this.unmaskedValue;
  }
  set typedValue(value) {
    if (this.format) {
      this.value = this.format(value, this);
    } else {
      this.unmaskedValue = String(value);
    }
  }
  /** Value that includes raw user input */
  get rawInputValue() {
    return this.extractInput(0, this.displayValue.length, {
      raw: true
    });
  }
  set rawInputValue(value) {
    this.resolve(value, {
      raw: true
    });
  }
  get displayValue() {
    return this.value;
  }
  get isComplete() {
    return true;
  }
  get isFilled() {
    return this.isComplete;
  }
  /** Finds nearest input position in direction */
  nearestInputPos(cursorPos, direction) {
    return cursorPos;
  }
  totalInputPositions(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    return Math.min(this.displayValue.length, toPos - fromPos);
  }
  /** Extracts value in range considering flags */
  extractInput(fromPos, toPos, flags) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    return this.displayValue.slice(fromPos, toPos);
  }
  /** Extracts tail in range */
  extractTail(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    return new ContinuousTailDetails(this.extractInput(fromPos, toPos), fromPos);
  }
  /** Appends tail */
  appendTail(tail) {
    if (isString(tail)) tail = new ContinuousTailDetails(String(tail));
    return tail.appendTo(this);
  }
  /** Appends char */
  _appendCharRaw(ch, flags) {
    if (!ch) return new ChangeDetails();
    this._value += ch;
    return new ChangeDetails({
      inserted: ch,
      rawInserted: ch
    });
  }
  /** Appends char */
  _appendChar(ch, flags, checkTail) {
    if (flags === void 0) {
      flags = {};
    }
    const consistentState = this.state;
    let details;
    [ch, details] = this.doPrepareChar(ch, flags);
    if (ch) {
      details = details.aggregate(this._appendCharRaw(ch, flags));
      if (!details.rawInserted && this.autofix === "pad") {
        const noFixState = this.state;
        this.state = consistentState;
        let fixDetails = this.pad(flags);
        const chDetails = this._appendCharRaw(ch, flags);
        fixDetails = fixDetails.aggregate(chDetails);
        if (chDetails.rawInserted || fixDetails.equals(details)) {
          details = fixDetails;
        } else {
          this.state = noFixState;
        }
      }
    }
    if (details.inserted) {
      let consistentTail;
      let appended = this.doValidate(flags) !== false;
      if (appended && checkTail != null) {
        const beforeTailState = this.state;
        if (this.overwrite === true) {
          consistentTail = checkTail.state;
          for (let i = 0; i < details.rawInserted.length; ++i) {
            checkTail.unshift(this.displayValue.length - details.tailShift);
          }
        }
        let tailDetails = this.appendTail(checkTail);
        appended = tailDetails.rawInserted.length === checkTail.toString().length;
        if (!(appended && tailDetails.inserted) && this.overwrite === "shift") {
          this.state = beforeTailState;
          consistentTail = checkTail.state;
          for (let i = 0; i < details.rawInserted.length; ++i) {
            checkTail.shift();
          }
          tailDetails = this.appendTail(checkTail);
          appended = tailDetails.rawInserted.length === checkTail.toString().length;
        }
        if (appended && tailDetails.inserted) this.state = beforeTailState;
      }
      if (!appended) {
        details = new ChangeDetails();
        this.state = consistentState;
        if (checkTail && consistentTail) checkTail.state = consistentTail;
      }
    }
    return details;
  }
  /** Appends optional placeholder at the end */
  _appendPlaceholder() {
    return new ChangeDetails();
  }
  /** Appends optional eager placeholder at the end */
  _appendEager() {
    return new ChangeDetails();
  }
  /** Appends symbols considering flags */
  append(str, flags, tail) {
    if (!isString(str)) throw new Error("value should be string");
    const checkTail = isString(tail) ? new ContinuousTailDetails(String(tail)) : tail;
    if (flags != null && flags.tail) flags._beforeTailState = this.state;
    let details;
    [str, details] = this.doPrepare(str, flags);
    for (let ci = 0; ci < str.length; ++ci) {
      const d = this._appendChar(str[ci], flags, checkTail);
      if (!d.rawInserted && !this.doSkipInvalid(str[ci], flags, checkTail)) break;
      details.aggregate(d);
    }
    if ((this.eager === true || this.eager === "append") && flags != null && flags.input && str) {
      details.aggregate(this._appendEager());
    }
    if (checkTail != null) {
      details.tailShift += this.appendTail(checkTail).tailShift;
    }
    return details;
  }
  remove(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    this._value = this.displayValue.slice(0, fromPos) + this.displayValue.slice(toPos);
    return new ChangeDetails();
  }
  /** Calls function and reapplies current value */
  withValueRefresh(fn) {
    if (this._refreshing || !this._initialized) return fn();
    this._refreshing = true;
    const rawInput = this.rawInputValue;
    const value = this.value;
    const ret = fn();
    this.rawInputValue = rawInput;
    if (this.value && this.value !== value && value.indexOf(this.value) === 0) {
      this.append(value.slice(this.displayValue.length), {}, "");
      this.doCommit();
    }
    delete this._refreshing;
    return ret;
  }
  runIsolated(fn) {
    if (this._isolated || !this._initialized) return fn(this);
    this._isolated = true;
    const state = this.state;
    const ret = fn(this);
    this.state = state;
    delete this._isolated;
    return ret;
  }
  doSkipInvalid(ch, flags, checkTail) {
    return Boolean(this.skipInvalid);
  }
  /** Prepares string before mask processing */
  doPrepare(str, flags) {
    if (flags === void 0) {
      flags = {};
    }
    return ChangeDetails.normalize(this.prepare ? this.prepare(str, this, flags) : str);
  }
  /** Prepares each char before mask processing */
  doPrepareChar(str, flags) {
    if (flags === void 0) {
      flags = {};
    }
    return ChangeDetails.normalize(this.prepareChar ? this.prepareChar(str, this, flags) : str);
  }
  /** Validates if value is acceptable */
  doValidate(flags) {
    return (!this.validate || this.validate(this.value, this, flags)) && (!this.parent || this.parent.doValidate(flags));
  }
  /** Does additional processing at the end of editing */
  doCommit() {
    if (this.commit) this.commit(this.value, this);
  }
  splice(start, deleteCount, inserted, removeDirection, flags) {
    if (inserted === void 0) {
      inserted = "";
    }
    if (removeDirection === void 0) {
      removeDirection = DIRECTION.NONE;
    }
    if (flags === void 0) {
      flags = {
        input: true
      };
    }
    const tailPos = start + deleteCount;
    const tail = this.extractTail(tailPos);
    const eagerRemove = this.eager === true || this.eager === "remove";
    let oldRawValue;
    if (eagerRemove) {
      removeDirection = forceDirection(removeDirection);
      oldRawValue = this.extractInput(0, tailPos, {
        raw: true
      });
    }
    let startChangePos = start;
    const details = new ChangeDetails();
    if (removeDirection !== DIRECTION.NONE) {
      startChangePos = this.nearestInputPos(start, deleteCount > 1 && start !== 0 && !eagerRemove ? DIRECTION.NONE : removeDirection);
      details.tailShift = startChangePos - start;
    }
    details.aggregate(this.remove(startChangePos));
    if (eagerRemove && removeDirection !== DIRECTION.NONE && oldRawValue === this.rawInputValue) {
      if (removeDirection === DIRECTION.FORCE_LEFT) {
        let valLength;
        while (oldRawValue === this.rawInputValue && (valLength = this.displayValue.length)) {
          details.aggregate(new ChangeDetails({
            tailShift: -1
          })).aggregate(this.remove(valLength - 1));
        }
      } else if (removeDirection === DIRECTION.FORCE_RIGHT) {
        tail.unshift();
      }
    }
    return details.aggregate(this.append(inserted, flags, tail));
  }
  maskEquals(mask) {
    return this.mask === mask;
  }
  optionsIsChanged(opts) {
    return !objectIncludes(this, opts);
  }
  typedValueEquals(value) {
    const tval = this.typedValue;
    return value === tval || _Masked.EMPTY_VALUES.includes(value) && _Masked.EMPTY_VALUES.includes(tval) || (this.format ? this.format(value, this) === this.format(this.typedValue, this) : false);
  }
  pad(flags) {
    return new ChangeDetails();
  }
};
Masked.DEFAULTS = {
  skipInvalid: true
};
Masked.EMPTY_VALUES = [void 0, null, ""];
IMask.Masked = Masked;

// ../node_modules/imask/esm/masked/pattern/chunk-tail-details.js
var ChunksTailDetails = class _ChunksTailDetails {
  /** */
  constructor(chunks, from) {
    if (chunks === void 0) {
      chunks = [];
    }
    if (from === void 0) {
      from = 0;
    }
    this.chunks = chunks;
    this.from = from;
  }
  toString() {
    return this.chunks.map(String).join("");
  }
  extend(tailChunk) {
    if (!String(tailChunk)) return;
    tailChunk = isString(tailChunk) ? new ContinuousTailDetails(String(tailChunk)) : tailChunk;
    const lastChunk = this.chunks[this.chunks.length - 1];
    const extendLast = lastChunk && // if stops are same or tail has no stop
    (lastChunk.stop === tailChunk.stop || tailChunk.stop == null) && // if tail chunk goes just after last chunk
    tailChunk.from === lastChunk.from + lastChunk.toString().length;
    if (tailChunk instanceof ContinuousTailDetails) {
      if (extendLast) {
        lastChunk.extend(tailChunk.toString());
      } else {
        this.chunks.push(tailChunk);
      }
    } else if (tailChunk instanceof _ChunksTailDetails) {
      if (tailChunk.stop == null) {
        let firstTailChunk;
        while (tailChunk.chunks.length && tailChunk.chunks[0].stop == null) {
          firstTailChunk = tailChunk.chunks.shift();
          firstTailChunk.from += tailChunk.from;
          this.extend(firstTailChunk);
        }
      }
      if (tailChunk.toString()) {
        tailChunk.stop = tailChunk.blockIndex;
        this.chunks.push(tailChunk);
      }
    }
  }
  appendTo(masked) {
    if (!(masked instanceof IMask.MaskedPattern)) {
      const tail = new ContinuousTailDetails(this.toString());
      return tail.appendTo(masked);
    }
    const details = new ChangeDetails();
    for (let ci = 0; ci < this.chunks.length; ++ci) {
      const chunk = this.chunks[ci];
      const lastBlockIter = masked._mapPosToBlock(masked.displayValue.length);
      const stop = chunk.stop;
      let chunkBlock;
      if (stop != null && // if block not found or stop is behind lastBlock
      (!lastBlockIter || lastBlockIter.index <= stop)) {
        if (chunk instanceof _ChunksTailDetails || // for continuous block also check if stop is exist
        masked._stops.indexOf(stop) >= 0) {
          details.aggregate(masked._appendPlaceholder(stop));
        }
        chunkBlock = chunk instanceof _ChunksTailDetails && masked._blocks[stop];
      }
      if (chunkBlock) {
        const tailDetails = chunkBlock.appendTail(chunk);
        details.aggregate(tailDetails);
        const remainChars = chunk.toString().slice(tailDetails.rawInserted.length);
        if (remainChars) details.aggregate(masked.append(remainChars, {
          tail: true
        }));
      } else {
        details.aggregate(masked.append(chunk.toString(), {
          tail: true
        }));
      }
    }
    return details;
  }
  get state() {
    return {
      chunks: this.chunks.map((c) => c.state),
      from: this.from,
      stop: this.stop,
      blockIndex: this.blockIndex
    };
  }
  set state(state) {
    const {
      chunks,
      ...props
    } = state;
    Object.assign(this, props);
    this.chunks = chunks.map((cstate) => {
      const chunk = "chunks" in cstate ? new _ChunksTailDetails() : new ContinuousTailDetails();
      chunk.state = cstate;
      return chunk;
    });
  }
  unshift(beforePos) {
    if (!this.chunks.length || beforePos != null && this.from >= beforePos) return "";
    const chunkShiftPos = beforePos != null ? beforePos - this.from : beforePos;
    let ci = 0;
    while (ci < this.chunks.length) {
      const chunk = this.chunks[ci];
      const shiftChar = chunk.unshift(chunkShiftPos);
      if (chunk.toString()) {
        if (!shiftChar) break;
        ++ci;
      } else {
        this.chunks.splice(ci, 1);
      }
      if (shiftChar) return shiftChar;
    }
    return "";
  }
  shift() {
    if (!this.chunks.length) return "";
    let ci = this.chunks.length - 1;
    while (0 <= ci) {
      const chunk = this.chunks[ci];
      const shiftChar = chunk.shift();
      if (chunk.toString()) {
        if (!shiftChar) break;
        --ci;
      } else {
        this.chunks.splice(ci, 1);
      }
      if (shiftChar) return shiftChar;
    }
    return "";
  }
};

// ../node_modules/imask/esm/masked/pattern/cursor.js
var PatternCursor = class {
  constructor(masked, pos) {
    this.masked = masked;
    this._log = [];
    const {
      offset: offset3,
      index
    } = masked._mapPosToBlock(pos) || (pos < 0 ? (
      // first
      {
        index: 0,
        offset: 0
      }
    ) : (
      // last
      {
        index: this.masked._blocks.length,
        offset: 0
      }
    ));
    this.offset = offset3;
    this.index = index;
    this.ok = false;
  }
  get block() {
    return this.masked._blocks[this.index];
  }
  get pos() {
    return this.masked._blockStartPos(this.index) + this.offset;
  }
  get state() {
    return {
      index: this.index,
      offset: this.offset,
      ok: this.ok
    };
  }
  set state(s) {
    Object.assign(this, s);
  }
  pushState() {
    this._log.push(this.state);
  }
  popState() {
    const s = this._log.pop();
    if (s) this.state = s;
    return s;
  }
  bindBlock() {
    if (this.block) return;
    if (this.index < 0) {
      this.index = 0;
      this.offset = 0;
    }
    if (this.index >= this.masked._blocks.length) {
      this.index = this.masked._blocks.length - 1;
      this.offset = this.block.displayValue.length;
    }
  }
  _pushLeft(fn) {
    this.pushState();
    for (this.bindBlock(); 0 <= this.index; --this.index, this.offset = ((_this$block = this.block) == null ? void 0 : _this$block.displayValue.length) || 0) {
      var _this$block;
      if (fn()) return this.ok = true;
    }
    return this.ok = false;
  }
  _pushRight(fn) {
    this.pushState();
    for (this.bindBlock(); this.index < this.masked._blocks.length; ++this.index, this.offset = 0) {
      if (fn()) return this.ok = true;
    }
    return this.ok = false;
  }
  pushLeftBeforeFilled() {
    return this._pushLeft(() => {
      if (this.block.isFixed || !this.block.value) return;
      this.offset = this.block.nearestInputPos(this.offset, DIRECTION.FORCE_LEFT);
      if (this.offset !== 0) return true;
    });
  }
  pushLeftBeforeInput() {
    return this._pushLeft(() => {
      if (this.block.isFixed) return;
      this.offset = this.block.nearestInputPos(this.offset, DIRECTION.LEFT);
      return true;
    });
  }
  pushLeftBeforeRequired() {
    return this._pushLeft(() => {
      if (this.block.isFixed || this.block.isOptional && !this.block.value) return;
      this.offset = this.block.nearestInputPos(this.offset, DIRECTION.LEFT);
      return true;
    });
  }
  pushRightBeforeFilled() {
    return this._pushRight(() => {
      if (this.block.isFixed || !this.block.value) return;
      this.offset = this.block.nearestInputPos(this.offset, DIRECTION.FORCE_RIGHT);
      if (this.offset !== this.block.value.length) return true;
    });
  }
  pushRightBeforeInput() {
    return this._pushRight(() => {
      if (this.block.isFixed) return;
      this.offset = this.block.nearestInputPos(this.offset, DIRECTION.NONE);
      return true;
    });
  }
  pushRightBeforeRequired() {
    return this._pushRight(() => {
      if (this.block.isFixed || this.block.isOptional && !this.block.value) return;
      this.offset = this.block.nearestInputPos(this.offset, DIRECTION.NONE);
      return true;
    });
  }
};

// ../node_modules/imask/esm/masked/pattern/fixed-definition.js
var PatternFixedDefinition = class {
  /** */
  /** */
  /** */
  /** */
  /** */
  /** */
  constructor(opts) {
    Object.assign(this, opts);
    this._value = "";
    this.isFixed = true;
  }
  get value() {
    return this._value;
  }
  get unmaskedValue() {
    return this.isUnmasking ? this.value : "";
  }
  get rawInputValue() {
    return this._isRawInput ? this.value : "";
  }
  get displayValue() {
    return this.value;
  }
  reset() {
    this._isRawInput = false;
    this._value = "";
  }
  remove(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this._value.length;
    }
    this._value = this._value.slice(0, fromPos) + this._value.slice(toPos);
    if (!this._value) this._isRawInput = false;
    return new ChangeDetails();
  }
  nearestInputPos(cursorPos, direction) {
    if (direction === void 0) {
      direction = DIRECTION.NONE;
    }
    const minPos = 0;
    const maxPos = this._value.length;
    switch (direction) {
      case DIRECTION.LEFT:
      case DIRECTION.FORCE_LEFT:
        return minPos;
      case DIRECTION.NONE:
      case DIRECTION.RIGHT:
      case DIRECTION.FORCE_RIGHT:
      default:
        return maxPos;
    }
  }
  totalInputPositions(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this._value.length;
    }
    return this._isRawInput ? toPos - fromPos : 0;
  }
  extractInput(fromPos, toPos, flags) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this._value.length;
    }
    if (flags === void 0) {
      flags = {};
    }
    return flags.raw && this._isRawInput && this._value.slice(fromPos, toPos) || "";
  }
  get isComplete() {
    return true;
  }
  get isFilled() {
    return Boolean(this._value);
  }
  _appendChar(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    if (this.isFilled) return new ChangeDetails();
    const appendEager = this.eager === true || this.eager === "append";
    const appended = this.char === ch;
    const isResolved = appended && (this.isUnmasking || flags.input || flags.raw) && (!flags.raw || !appendEager) && !flags.tail;
    const details = new ChangeDetails({
      inserted: this.char,
      rawInserted: isResolved ? this.char : ""
    });
    this._value = this.char;
    this._isRawInput = isResolved && (flags.raw || flags.input);
    return details;
  }
  _appendEager() {
    return this._appendChar(this.char, {
      tail: true
    });
  }
  _appendPlaceholder() {
    const details = new ChangeDetails();
    if (this.isFilled) return details;
    this._value = details.inserted = this.char;
    return details;
  }
  extractTail() {
    return new ContinuousTailDetails("");
  }
  appendTail(tail) {
    if (isString(tail)) tail = new ContinuousTailDetails(String(tail));
    return tail.appendTo(this);
  }
  append(str, flags, tail) {
    const details = this._appendChar(str[0], flags);
    if (tail != null) {
      details.tailShift += this.appendTail(tail).tailShift;
    }
    return details;
  }
  doCommit() {
  }
  get state() {
    return {
      _value: this._value,
      _rawInputValue: this.rawInputValue
    };
  }
  set state(state) {
    this._value = state._value;
    this._isRawInput = Boolean(state._rawInputValue);
  }
  pad(flags) {
    return this._appendPlaceholder();
  }
};

// ../node_modules/imask/esm/masked/pattern/input-definition.js
var PatternInputDefinition = class {
  /** */
  /** */
  /** */
  /** */
  /** */
  /** */
  /** */
  /** */
  constructor(opts) {
    const {
      parent,
      isOptional,
      placeholderChar,
      displayChar,
      lazy,
      eager,
      ...maskOpts
    } = opts;
    this.masked = createMask(maskOpts);
    Object.assign(this, {
      parent,
      isOptional,
      placeholderChar,
      displayChar,
      lazy,
      eager
    });
  }
  reset() {
    this.isFilled = false;
    this.masked.reset();
  }
  remove(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.value.length;
    }
    if (fromPos === 0 && toPos >= 1) {
      this.isFilled = false;
      return this.masked.remove(fromPos, toPos);
    }
    return new ChangeDetails();
  }
  get value() {
    return this.masked.value || (this.isFilled && !this.isOptional ? this.placeholderChar : "");
  }
  get unmaskedValue() {
    return this.masked.unmaskedValue;
  }
  get rawInputValue() {
    return this.masked.rawInputValue;
  }
  get displayValue() {
    return this.masked.value && this.displayChar || this.value;
  }
  get isComplete() {
    return Boolean(this.masked.value) || this.isOptional;
  }
  _appendChar(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    if (this.isFilled) return new ChangeDetails();
    const state = this.masked.state;
    let details = this.masked._appendChar(ch, this.currentMaskFlags(flags));
    if (details.inserted && this.doValidate(flags) === false) {
      details = new ChangeDetails();
      this.masked.state = state;
    }
    if (!details.inserted && !this.isOptional && !this.lazy && !flags.input) {
      details.inserted = this.placeholderChar;
    }
    details.skip = !details.inserted && !this.isOptional;
    this.isFilled = Boolean(details.inserted);
    return details;
  }
  append(str, flags, tail) {
    return this.masked.append(str, this.currentMaskFlags(flags), tail);
  }
  _appendPlaceholder() {
    if (this.isFilled || this.isOptional) return new ChangeDetails();
    this.isFilled = true;
    return new ChangeDetails({
      inserted: this.placeholderChar
    });
  }
  _appendEager() {
    return new ChangeDetails();
  }
  extractTail(fromPos, toPos) {
    return this.masked.extractTail(fromPos, toPos);
  }
  appendTail(tail) {
    return this.masked.appendTail(tail);
  }
  extractInput(fromPos, toPos, flags) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.value.length;
    }
    return this.masked.extractInput(fromPos, toPos, flags);
  }
  nearestInputPos(cursorPos, direction) {
    if (direction === void 0) {
      direction = DIRECTION.NONE;
    }
    const minPos = 0;
    const maxPos = this.value.length;
    const boundPos = Math.min(Math.max(cursorPos, minPos), maxPos);
    switch (direction) {
      case DIRECTION.LEFT:
      case DIRECTION.FORCE_LEFT:
        return this.isComplete ? boundPos : minPos;
      case DIRECTION.RIGHT:
      case DIRECTION.FORCE_RIGHT:
        return this.isComplete ? boundPos : maxPos;
      case DIRECTION.NONE:
      default:
        return boundPos;
    }
  }
  totalInputPositions(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.value.length;
    }
    return this.value.slice(fromPos, toPos).length;
  }
  doValidate(flags) {
    return this.masked.doValidate(this.currentMaskFlags(flags)) && (!this.parent || this.parent.doValidate(this.currentMaskFlags(flags)));
  }
  doCommit() {
    this.masked.doCommit();
  }
  get state() {
    return {
      _value: this.value,
      _rawInputValue: this.rawInputValue,
      masked: this.masked.state,
      isFilled: this.isFilled
    };
  }
  set state(state) {
    this.masked.state = state.masked;
    this.isFilled = state.isFilled;
  }
  currentMaskFlags(flags) {
    var _flags$_beforeTailSta;
    return {
      ...flags,
      _beforeTailState: (flags == null || (_flags$_beforeTailSta = flags._beforeTailState) == null ? void 0 : _flags$_beforeTailSta.masked) || (flags == null ? void 0 : flags._beforeTailState)
    };
  }
  pad(flags) {
    return new ChangeDetails();
  }
};
PatternInputDefinition.DEFAULT_DEFINITIONS = {
  "0": /\d/,
  "a": /[\u0041-\u005A\u0061-\u007A\u00AA\u00B5\u00BA\u00C0-\u00D6\u00D8-\u00F6\u00F8-\u02C1\u02C6-\u02D1\u02E0-\u02E4\u02EC\u02EE\u0370-\u0374\u0376\u0377\u037A-\u037D\u0386\u0388-\u038A\u038C\u038E-\u03A1\u03A3-\u03F5\u03F7-\u0481\u048A-\u0527\u0531-\u0556\u0559\u0561-\u0587\u05D0-\u05EA\u05F0-\u05F2\u0620-\u064A\u066E\u066F\u0671-\u06D3\u06D5\u06E5\u06E6\u06EE\u06EF\u06FA-\u06FC\u06FF\u0710\u0712-\u072F\u074D-\u07A5\u07B1\u07CA-\u07EA\u07F4\u07F5\u07FA\u0800-\u0815\u081A\u0824\u0828\u0840-\u0858\u08A0\u08A2-\u08AC\u0904-\u0939\u093D\u0950\u0958-\u0961\u0971-\u0977\u0979-\u097F\u0985-\u098C\u098F\u0990\u0993-\u09A8\u09AA-\u09B0\u09B2\u09B6-\u09B9\u09BD\u09CE\u09DC\u09DD\u09DF-\u09E1\u09F0\u09F1\u0A05-\u0A0A\u0A0F\u0A10\u0A13-\u0A28\u0A2A-\u0A30\u0A32\u0A33\u0A35\u0A36\u0A38\u0A39\u0A59-\u0A5C\u0A5E\u0A72-\u0A74\u0A85-\u0A8D\u0A8F-\u0A91\u0A93-\u0AA8\u0AAA-\u0AB0\u0AB2\u0AB3\u0AB5-\u0AB9\u0ABD\u0AD0\u0AE0\u0AE1\u0B05-\u0B0C\u0B0F\u0B10\u0B13-\u0B28\u0B2A-\u0B30\u0B32\u0B33\u0B35-\u0B39\u0B3D\u0B5C\u0B5D\u0B5F-\u0B61\u0B71\u0B83\u0B85-\u0B8A\u0B8E-\u0B90\u0B92-\u0B95\u0B99\u0B9A\u0B9C\u0B9E\u0B9F\u0BA3\u0BA4\u0BA8-\u0BAA\u0BAE-\u0BB9\u0BD0\u0C05-\u0C0C\u0C0E-\u0C10\u0C12-\u0C28\u0C2A-\u0C33\u0C35-\u0C39\u0C3D\u0C58\u0C59\u0C60\u0C61\u0C85-\u0C8C\u0C8E-\u0C90\u0C92-\u0CA8\u0CAA-\u0CB3\u0CB5-\u0CB9\u0CBD\u0CDE\u0CE0\u0CE1\u0CF1\u0CF2\u0D05-\u0D0C\u0D0E-\u0D10\u0D12-\u0D3A\u0D3D\u0D4E\u0D60\u0D61\u0D7A-\u0D7F\u0D85-\u0D96\u0D9A-\u0DB1\u0DB3-\u0DBB\u0DBD\u0DC0-\u0DC6\u0E01-\u0E30\u0E32\u0E33\u0E40-\u0E46\u0E81\u0E82\u0E84\u0E87\u0E88\u0E8A\u0E8D\u0E94-\u0E97\u0E99-\u0E9F\u0EA1-\u0EA3\u0EA5\u0EA7\u0EAA\u0EAB\u0EAD-\u0EB0\u0EB2\u0EB3\u0EBD\u0EC0-\u0EC4\u0EC6\u0EDC-\u0EDF\u0F00\u0F40-\u0F47\u0F49-\u0F6C\u0F88-\u0F8C\u1000-\u102A\u103F\u1050-\u1055\u105A-\u105D\u1061\u1065\u1066\u106E-\u1070\u1075-\u1081\u108E\u10A0-\u10C5\u10C7\u10CD\u10D0-\u10FA\u10FC-\u1248\u124A-\u124D\u1250-\u1256\u1258\u125A-\u125D\u1260-\u1288\u128A-\u128D\u1290-\u12B0\u12B2-\u12B5\u12B8-\u12BE\u12C0\u12C2-\u12C5\u12C8-\u12D6\u12D8-\u1310\u1312-\u1315\u1318-\u135A\u1380-\u138F\u13A0-\u13F4\u1401-\u166C\u166F-\u167F\u1681-\u169A\u16A0-\u16EA\u1700-\u170C\u170E-\u1711\u1720-\u1731\u1740-\u1751\u1760-\u176C\u176E-\u1770\u1780-\u17B3\u17D7\u17DC\u1820-\u1877\u1880-\u18A8\u18AA\u18B0-\u18F5\u1900-\u191C\u1950-\u196D\u1970-\u1974\u1980-\u19AB\u19C1-\u19C7\u1A00-\u1A16\u1A20-\u1A54\u1AA7\u1B05-\u1B33\u1B45-\u1B4B\u1B83-\u1BA0\u1BAE\u1BAF\u1BBA-\u1BE5\u1C00-\u1C23\u1C4D-\u1C4F\u1C5A-\u1C7D\u1CE9-\u1CEC\u1CEE-\u1CF1\u1CF5\u1CF6\u1D00-\u1DBF\u1E00-\u1F15\u1F18-\u1F1D\u1F20-\u1F45\u1F48-\u1F4D\u1F50-\u1F57\u1F59\u1F5B\u1F5D\u1F5F-\u1F7D\u1F80-\u1FB4\u1FB6-\u1FBC\u1FBE\u1FC2-\u1FC4\u1FC6-\u1FCC\u1FD0-\u1FD3\u1FD6-\u1FDB\u1FE0-\u1FEC\u1FF2-\u1FF4\u1FF6-\u1FFC\u2071\u207F\u2090-\u209C\u2102\u2107\u210A-\u2113\u2115\u2119-\u211D\u2124\u2126\u2128\u212A-\u212D\u212F-\u2139\u213C-\u213F\u2145-\u2149\u214E\u2183\u2184\u2C00-\u2C2E\u2C30-\u2C5E\u2C60-\u2CE4\u2CEB-\u2CEE\u2CF2\u2CF3\u2D00-\u2D25\u2D27\u2D2D\u2D30-\u2D67\u2D6F\u2D80-\u2D96\u2DA0-\u2DA6\u2DA8-\u2DAE\u2DB0-\u2DB6\u2DB8-\u2DBE\u2DC0-\u2DC6\u2DC8-\u2DCE\u2DD0-\u2DD6\u2DD8-\u2DDE\u2E2F\u3005\u3006\u3031-\u3035\u303B\u303C\u3041-\u3096\u309D-\u309F\u30A1-\u30FA\u30FC-\u30FF\u3105-\u312D\u3131-\u318E\u31A0-\u31BA\u31F0-\u31FF\u3400-\u4DB5\u4E00-\u9FCC\uA000-\uA48C\uA4D0-\uA4FD\uA500-\uA60C\uA610-\uA61F\uA62A\uA62B\uA640-\uA66E\uA67F-\uA697\uA6A0-\uA6E5\uA717-\uA71F\uA722-\uA788\uA78B-\uA78E\uA790-\uA793\uA7A0-\uA7AA\uA7F8-\uA801\uA803-\uA805\uA807-\uA80A\uA80C-\uA822\uA840-\uA873\uA882-\uA8B3\uA8F2-\uA8F7\uA8FB\uA90A-\uA925\uA930-\uA946\uA960-\uA97C\uA984-\uA9B2\uA9CF\uAA00-\uAA28\uAA40-\uAA42\uAA44-\uAA4B\uAA60-\uAA76\uAA7A\uAA80-\uAAAF\uAAB1\uAAB5\uAAB6\uAAB9-\uAABD\uAAC0\uAAC2\uAADB-\uAADD\uAAE0-\uAAEA\uAAF2-\uAAF4\uAB01-\uAB06\uAB09-\uAB0E\uAB11-\uAB16\uAB20-\uAB26\uAB28-\uAB2E\uABC0-\uABE2\uAC00-\uD7A3\uD7B0-\uD7C6\uD7CB-\uD7FB\uF900-\uFA6D\uFA70-\uFAD9\uFB00-\uFB06\uFB13-\uFB17\uFB1D\uFB1F-\uFB28\uFB2A-\uFB36\uFB38-\uFB3C\uFB3E\uFB40\uFB41\uFB43\uFB44\uFB46-\uFBB1\uFBD3-\uFD3D\uFD50-\uFD8F\uFD92-\uFDC7\uFDF0-\uFDFB\uFE70-\uFE74\uFE76-\uFEFC\uFF21-\uFF3A\uFF41-\uFF5A\uFF66-\uFFBE\uFFC2-\uFFC7\uFFCA-\uFFCF\uFFD2-\uFFD7\uFFDA-\uFFDC]/,
  // http://stackoverflow.com/a/22075070
  "*": /./
};

// ../node_modules/imask/esm/masked/regexp.js
var MaskedRegExp = class extends Masked {
  /** */
  /** Enable characters overwriting */
  /** */
  /** */
  /** */
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    const mask = opts.mask;
    if (mask) opts.validate = (value) => value.search(mask) >= 0;
    super._update(opts);
  }
};
IMask.MaskedRegExp = MaskedRegExp;

// ../node_modules/imask/esm/masked/pattern.js
var MaskedPattern = class _MaskedPattern extends Masked {
  /** */
  /** */
  /** Single char for empty input */
  /** Single char for filled input */
  /** Show placeholder only when needed */
  /** Enable characters overwriting */
  /** */
  /** */
  /** */
  constructor(opts) {
    super({
      ..._MaskedPattern.DEFAULTS,
      ...opts,
      definitions: Object.assign({}, PatternInputDefinition.DEFAULT_DEFINITIONS, opts == null ? void 0 : opts.definitions)
    });
  }
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    opts.definitions = Object.assign({}, this.definitions, opts.definitions);
    super._update(opts);
    this._rebuildMask();
  }
  _rebuildMask() {
    const defs = this.definitions;
    this._blocks = [];
    this.exposeBlock = void 0;
    this._stops = [];
    this._maskedBlocks = {};
    const pattern = this.mask;
    if (!pattern || !defs) return;
    let unmaskingBlock = false;
    let optionalBlock = false;
    for (let i = 0; i < pattern.length; ++i) {
      if (this.blocks) {
        const p = pattern.slice(i);
        const bNames = Object.keys(this.blocks).filter((bName2) => p.indexOf(bName2) === 0);
        bNames.sort((a, b) => b.length - a.length);
        const bName = bNames[0];
        if (bName) {
          const {
            expose,
            repeat,
            ...bOpts
          } = normalizeOpts(this.blocks[bName]);
          const blockOpts = {
            lazy: this.lazy,
            eager: this.eager,
            placeholderChar: this.placeholderChar,
            displayChar: this.displayChar,
            overwrite: this.overwrite,
            autofix: this.autofix,
            ...bOpts,
            repeat,
            parent: this
          };
          const maskedBlock = repeat != null ? new IMask.RepeatBlock(
            blockOpts
            /* TODO */
          ) : createMask(blockOpts);
          if (maskedBlock) {
            this._blocks.push(maskedBlock);
            if (expose) this.exposeBlock = maskedBlock;
            if (!this._maskedBlocks[bName]) this._maskedBlocks[bName] = [];
            this._maskedBlocks[bName].push(this._blocks.length - 1);
          }
          i += bName.length - 1;
          continue;
        }
      }
      let char = pattern[i];
      let isInput = char in defs;
      if (char === _MaskedPattern.STOP_CHAR) {
        this._stops.push(this._blocks.length);
        continue;
      }
      if (char === "{" || char === "}") {
        unmaskingBlock = !unmaskingBlock;
        continue;
      }
      if (char === "[" || char === "]") {
        optionalBlock = !optionalBlock;
        continue;
      }
      if (char === _MaskedPattern.ESCAPE_CHAR) {
        ++i;
        char = pattern[i];
        if (!char) break;
        isInput = false;
      }
      const def = isInput ? new PatternInputDefinition({
        isOptional: optionalBlock,
        lazy: this.lazy,
        eager: this.eager,
        placeholderChar: this.placeholderChar,
        displayChar: this.displayChar,
        ...normalizeOpts(defs[char]),
        parent: this
      }) : new PatternFixedDefinition({
        char,
        eager: this.eager,
        isUnmasking: unmaskingBlock
      });
      this._blocks.push(def);
    }
  }
  get state() {
    return {
      ...super.state,
      _blocks: this._blocks.map((b) => b.state)
    };
  }
  set state(state) {
    if (!state) {
      this.reset();
      return;
    }
    const {
      _blocks,
      ...maskedState
    } = state;
    this._blocks.forEach((b, bi) => b.state = _blocks[bi]);
    super.state = maskedState;
  }
  reset() {
    super.reset();
    this._blocks.forEach((b) => b.reset());
  }
  get isComplete() {
    return this.exposeBlock ? this.exposeBlock.isComplete : this._blocks.every((b) => b.isComplete);
  }
  get isFilled() {
    return this._blocks.every((b) => b.isFilled);
  }
  get isFixed() {
    return this._blocks.every((b) => b.isFixed);
  }
  get isOptional() {
    return this._blocks.every((b) => b.isOptional);
  }
  doCommit() {
    this._blocks.forEach((b) => b.doCommit());
    super.doCommit();
  }
  get unmaskedValue() {
    return this.exposeBlock ? this.exposeBlock.unmaskedValue : this._blocks.reduce((str, b) => str += b.unmaskedValue, "");
  }
  set unmaskedValue(unmaskedValue) {
    if (this.exposeBlock) {
      const tail = this.extractTail(this._blockStartPos(this._blocks.indexOf(this.exposeBlock)) + this.exposeBlock.displayValue.length);
      this.exposeBlock.unmaskedValue = unmaskedValue;
      this.appendTail(tail);
      this.doCommit();
    } else super.unmaskedValue = unmaskedValue;
  }
  get value() {
    return this.exposeBlock ? this.exposeBlock.value : (
      // TODO return _value when not in change?
      this._blocks.reduce((str, b) => str += b.value, "")
    );
  }
  set value(value) {
    if (this.exposeBlock) {
      const tail = this.extractTail(this._blockStartPos(this._blocks.indexOf(this.exposeBlock)) + this.exposeBlock.displayValue.length);
      this.exposeBlock.value = value;
      this.appendTail(tail);
      this.doCommit();
    } else super.value = value;
  }
  get typedValue() {
    return this.exposeBlock ? this.exposeBlock.typedValue : super.typedValue;
  }
  set typedValue(value) {
    if (this.exposeBlock) {
      const tail = this.extractTail(this._blockStartPos(this._blocks.indexOf(this.exposeBlock)) + this.exposeBlock.displayValue.length);
      this.exposeBlock.typedValue = value;
      this.appendTail(tail);
      this.doCommit();
    } else super.typedValue = value;
  }
  get displayValue() {
    return this._blocks.reduce((str, b) => str += b.displayValue, "");
  }
  appendTail(tail) {
    return super.appendTail(tail).aggregate(this._appendPlaceholder());
  }
  _appendEager() {
    var _this$_mapPosToBlock;
    const details = new ChangeDetails();
    let startBlockIndex = (_this$_mapPosToBlock = this._mapPosToBlock(this.displayValue.length)) == null ? void 0 : _this$_mapPosToBlock.index;
    if (startBlockIndex == null) return details;
    if (this._blocks[startBlockIndex].isFilled) ++startBlockIndex;
    for (let bi = startBlockIndex; bi < this._blocks.length; ++bi) {
      const d = this._blocks[bi]._appendEager();
      if (!d.inserted) break;
      details.aggregate(d);
    }
    return details;
  }
  _appendCharRaw(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    const blockIter = this._mapPosToBlock(this.displayValue.length);
    const details = new ChangeDetails();
    if (!blockIter) return details;
    for (let bi = blockIter.index, block; block = this._blocks[bi]; ++bi) {
      var _flags$_beforeTailSta;
      const blockDetails = block._appendChar(ch, {
        ...flags,
        _beforeTailState: (_flags$_beforeTailSta = flags._beforeTailState) == null || (_flags$_beforeTailSta = _flags$_beforeTailSta._blocks) == null ? void 0 : _flags$_beforeTailSta[bi]
      });
      details.aggregate(blockDetails);
      if (blockDetails.consumed) break;
    }
    return details;
  }
  extractTail(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    const chunkTail = new ChunksTailDetails();
    if (fromPos === toPos) return chunkTail;
    this._forEachBlocksInRange(fromPos, toPos, (b, bi, bFromPos, bToPos) => {
      const blockChunk = b.extractTail(bFromPos, bToPos);
      blockChunk.stop = this._findStopBefore(bi);
      blockChunk.from = this._blockStartPos(bi);
      if (blockChunk instanceof ChunksTailDetails) blockChunk.blockIndex = bi;
      chunkTail.extend(blockChunk);
    });
    return chunkTail;
  }
  extractInput(fromPos, toPos, flags) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    if (flags === void 0) {
      flags = {};
    }
    if (fromPos === toPos) return "";
    let input = "";
    this._forEachBlocksInRange(fromPos, toPos, (b, _, fromPos2, toPos2) => {
      input += b.extractInput(fromPos2, toPos2, flags);
    });
    return input;
  }
  _findStopBefore(blockIndex) {
    let stopBefore;
    for (let si = 0; si < this._stops.length; ++si) {
      const stop = this._stops[si];
      if (stop <= blockIndex) stopBefore = stop;
      else break;
    }
    return stopBefore;
  }
  /** Appends placeholder depending on laziness */
  _appendPlaceholder(toBlockIndex) {
    const details = new ChangeDetails();
    if (this.lazy && toBlockIndex == null) return details;
    const startBlockIter = this._mapPosToBlock(this.displayValue.length);
    if (!startBlockIter) return details;
    const startBlockIndex = startBlockIter.index;
    const endBlockIndex = toBlockIndex != null ? toBlockIndex : this._blocks.length;
    this._blocks.slice(startBlockIndex, endBlockIndex).forEach((b) => {
      if (!b.lazy || toBlockIndex != null) {
        var _blocks2;
        details.aggregate(b._appendPlaceholder((_blocks2 = b._blocks) == null ? void 0 : _blocks2.length));
      }
    });
    return details;
  }
  /** Finds block in pos */
  _mapPosToBlock(pos) {
    let accVal = "";
    for (let bi = 0; bi < this._blocks.length; ++bi) {
      const block = this._blocks[bi];
      const blockStartPos = accVal.length;
      accVal += block.displayValue;
      if (pos <= accVal.length) {
        return {
          index: bi,
          offset: pos - blockStartPos
        };
      }
    }
  }
  _blockStartPos(blockIndex) {
    return this._blocks.slice(0, blockIndex).reduce((pos, b) => pos += b.displayValue.length, 0);
  }
  _forEachBlocksInRange(fromPos, toPos, fn) {
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    const fromBlockIter = this._mapPosToBlock(fromPos);
    if (fromBlockIter) {
      const toBlockIter = this._mapPosToBlock(toPos);
      const isSameBlock = toBlockIter && fromBlockIter.index === toBlockIter.index;
      const fromBlockStartPos = fromBlockIter.offset;
      const fromBlockEndPos = toBlockIter && isSameBlock ? toBlockIter.offset : this._blocks[fromBlockIter.index].displayValue.length;
      fn(this._blocks[fromBlockIter.index], fromBlockIter.index, fromBlockStartPos, fromBlockEndPos);
      if (toBlockIter && !isSameBlock) {
        for (let bi = fromBlockIter.index + 1; bi < toBlockIter.index; ++bi) {
          fn(this._blocks[bi], bi, 0, this._blocks[bi].displayValue.length);
        }
        fn(this._blocks[toBlockIter.index], toBlockIter.index, 0, toBlockIter.offset);
      }
    }
  }
  remove(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    const removeDetails = super.remove(fromPos, toPos);
    this._forEachBlocksInRange(fromPos, toPos, (b, _, bFromPos, bToPos) => {
      removeDetails.aggregate(b.remove(bFromPos, bToPos));
    });
    return removeDetails;
  }
  nearestInputPos(cursorPos, direction) {
    if (direction === void 0) {
      direction = DIRECTION.NONE;
    }
    if (!this._blocks.length) return 0;
    const cursor = new PatternCursor(this, cursorPos);
    if (direction === DIRECTION.NONE) {
      if (cursor.pushRightBeforeInput()) return cursor.pos;
      cursor.popState();
      if (cursor.pushLeftBeforeInput()) return cursor.pos;
      return this.displayValue.length;
    }
    if (direction === DIRECTION.LEFT || direction === DIRECTION.FORCE_LEFT) {
      if (direction === DIRECTION.LEFT) {
        cursor.pushRightBeforeFilled();
        if (cursor.ok && cursor.pos === cursorPos) return cursorPos;
        cursor.popState();
      }
      cursor.pushLeftBeforeInput();
      cursor.pushLeftBeforeRequired();
      cursor.pushLeftBeforeFilled();
      if (direction === DIRECTION.LEFT) {
        cursor.pushRightBeforeInput();
        cursor.pushRightBeforeRequired();
        if (cursor.ok && cursor.pos <= cursorPos) return cursor.pos;
        cursor.popState();
        if (cursor.ok && cursor.pos <= cursorPos) return cursor.pos;
        cursor.popState();
      }
      if (cursor.ok) return cursor.pos;
      if (direction === DIRECTION.FORCE_LEFT) return 0;
      cursor.popState();
      if (cursor.ok) return cursor.pos;
      cursor.popState();
      if (cursor.ok) return cursor.pos;
      return 0;
    }
    if (direction === DIRECTION.RIGHT || direction === DIRECTION.FORCE_RIGHT) {
      cursor.pushRightBeforeInput();
      cursor.pushRightBeforeRequired();
      if (cursor.pushRightBeforeFilled()) return cursor.pos;
      if (direction === DIRECTION.FORCE_RIGHT) return this.displayValue.length;
      cursor.popState();
      if (cursor.ok) return cursor.pos;
      cursor.popState();
      if (cursor.ok) return cursor.pos;
      return this.nearestInputPos(cursorPos, DIRECTION.LEFT);
    }
    return cursorPos;
  }
  totalInputPositions(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    let total = 0;
    this._forEachBlocksInRange(fromPos, toPos, (b, _, bFromPos, bToPos) => {
      total += b.totalInputPositions(bFromPos, bToPos);
    });
    return total;
  }
  /** Get block by name */
  maskedBlock(name) {
    return this.maskedBlocks(name)[0];
  }
  /** Get all blocks by name */
  maskedBlocks(name) {
    const indices = this._maskedBlocks[name];
    if (!indices) return [];
    return indices.map((gi) => this._blocks[gi]);
  }
  pad(flags) {
    const details = new ChangeDetails();
    this._forEachBlocksInRange(0, this.displayValue.length, (b) => details.aggregate(b.pad(flags)));
    return details;
  }
};
MaskedPattern.DEFAULTS = {
  ...Masked.DEFAULTS,
  lazy: true,
  placeholderChar: "_"
};
MaskedPattern.STOP_CHAR = "`";
MaskedPattern.ESCAPE_CHAR = "\\";
MaskedPattern.InputDefinition = PatternInputDefinition;
MaskedPattern.FixedDefinition = PatternFixedDefinition;
IMask.MaskedPattern = MaskedPattern;

// ../node_modules/imask/esm/masked/range.js
var MaskedRange = class extends MaskedPattern {
  /**
    Optionally sets max length of pattern.
    Used when pattern length is longer then `to` param length. Pads zeros at start in this case.
  */
  /** Min bound */
  /** Max bound */
  get _matchFrom() {
    return this.maxLength - String(this.from).length;
  }
  constructor(opts) {
    super(opts);
  }
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    const {
      to = this.to || 0,
      from = this.from || 0,
      maxLength = this.maxLength || 0,
      autofix = this.autofix,
      ...patternOpts
    } = opts;
    this.to = to;
    this.from = from;
    this.maxLength = Math.max(String(to).length, maxLength);
    this.autofix = autofix;
    const fromStr = String(this.from).padStart(this.maxLength, "0");
    const toStr = String(this.to).padStart(this.maxLength, "0");
    let sameCharsCount = 0;
    while (sameCharsCount < toStr.length && toStr[sameCharsCount] === fromStr[sameCharsCount]) ++sameCharsCount;
    patternOpts.mask = toStr.slice(0, sameCharsCount).replace(/0/g, "\\0") + "0".repeat(this.maxLength - sameCharsCount);
    super._update(patternOpts);
  }
  get isComplete() {
    return super.isComplete && Boolean(this.value);
  }
  boundaries(str) {
    let minstr = "";
    let maxstr = "";
    const [, placeholder, num] = str.match(/^(\D*)(\d*)(\D*)/) || [];
    if (num) {
      minstr = "0".repeat(placeholder.length) + num;
      maxstr = "9".repeat(placeholder.length) + num;
    }
    minstr = minstr.padEnd(this.maxLength, "0");
    maxstr = maxstr.padEnd(this.maxLength, "9");
    return [minstr, maxstr];
  }
  doPrepareChar(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    let details;
    [ch, details] = super.doPrepareChar(ch.replace(/\D/g, ""), flags);
    if (!ch) details.skip = !this.isComplete;
    return [ch, details];
  }
  _appendCharRaw(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    if (!this.autofix || this.value.length + 1 > this.maxLength) return super._appendCharRaw(ch, flags);
    const fromStr = String(this.from).padStart(this.maxLength, "0");
    const toStr = String(this.to).padStart(this.maxLength, "0");
    const [minstr, maxstr] = this.boundaries(this.value + ch);
    if (Number(maxstr) < this.from) return super._appendCharRaw(fromStr[this.value.length], flags);
    if (Number(minstr) > this.to) {
      if (!flags.tail && this.autofix === "pad" && this.value.length + 1 < this.maxLength) {
        return super._appendCharRaw(fromStr[this.value.length], flags).aggregate(this._appendCharRaw(ch, flags));
      }
      return super._appendCharRaw(toStr[this.value.length], flags);
    }
    return super._appendCharRaw(ch, flags);
  }
  doValidate(flags) {
    const str = this.value;
    const firstNonZero = str.search(/[^0]/);
    if (firstNonZero === -1 && str.length <= this._matchFrom) return true;
    const [minstr, maxstr] = this.boundaries(str);
    return this.from <= Number(maxstr) && Number(minstr) <= this.to && super.doValidate(flags);
  }
  pad(flags) {
    const details = new ChangeDetails();
    if (this.value.length === this.maxLength) return details;
    const value = this.value;
    const padLength = this.maxLength - this.value.length;
    if (padLength) {
      this.reset();
      for (let i = 0; i < padLength; ++i) {
        details.aggregate(super._appendCharRaw("0", flags));
      }
      value.split("").forEach((ch) => this._appendCharRaw(ch));
    }
    return details;
  }
};
IMask.MaskedRange = MaskedRange;

// ../node_modules/imask/esm/masked/date.js
var DefaultPattern = "d{.}`m{.}`Y";
var MaskedDate = class _MaskedDate extends MaskedPattern {
  static extractPatternOptions(opts) {
    const {
      mask,
      pattern,
      ...patternOpts
    } = opts;
    return {
      ...patternOpts,
      mask: isString(mask) ? mask : pattern
    };
  }
  /** Pattern mask for date according to {@link MaskedDate#format} */
  /** Start date */
  /** End date */
  /** Format typed value to string */
  /** Parse string to get typed value */
  constructor(opts) {
    super(_MaskedDate.extractPatternOptions({
      ..._MaskedDate.DEFAULTS,
      ...opts
    }));
  }
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    const {
      mask,
      pattern,
      blocks,
      ...patternOpts
    } = {
      ..._MaskedDate.DEFAULTS,
      ...opts
    };
    const patternBlocks = Object.assign({}, _MaskedDate.GET_DEFAULT_BLOCKS());
    if (opts.min) patternBlocks.Y.from = opts.min.getFullYear();
    if (opts.max) patternBlocks.Y.to = opts.max.getFullYear();
    if (opts.min && opts.max && patternBlocks.Y.from === patternBlocks.Y.to) {
      patternBlocks.m.from = opts.min.getMonth() + 1;
      patternBlocks.m.to = opts.max.getMonth() + 1;
      if (patternBlocks.m.from === patternBlocks.m.to) {
        patternBlocks.d.from = opts.min.getDate();
        patternBlocks.d.to = opts.max.getDate();
      }
    }
    Object.assign(patternBlocks, this.blocks, blocks);
    super._update({
      ...patternOpts,
      mask: isString(mask) ? mask : pattern,
      blocks: patternBlocks
    });
  }
  doValidate(flags) {
    const date = this.date;
    return super.doValidate(flags) && (!this.isComplete || this.isDateExist(this.value) && date != null && (this.min == null || this.min <= date) && (this.max == null || date <= this.max));
  }
  /** Checks if date is exists */
  isDateExist(str) {
    return this.format(this.parse(str, this), this).indexOf(str) >= 0;
  }
  /** Parsed Date */
  get date() {
    return this.typedValue;
  }
  set date(date) {
    this.typedValue = date;
  }
  get typedValue() {
    return this.isComplete ? super.typedValue : null;
  }
  set typedValue(value) {
    super.typedValue = value;
  }
  maskEquals(mask) {
    return mask === Date || super.maskEquals(mask);
  }
  optionsIsChanged(opts) {
    return super.optionsIsChanged(_MaskedDate.extractPatternOptions(opts));
  }
};
MaskedDate.GET_DEFAULT_BLOCKS = () => ({
  d: {
    mask: MaskedRange,
    from: 1,
    to: 31,
    maxLength: 2
  },
  m: {
    mask: MaskedRange,
    from: 1,
    to: 12,
    maxLength: 2
  },
  Y: {
    mask: MaskedRange,
    from: 1900,
    to: 9999
  }
});
MaskedDate.DEFAULTS = {
  ...MaskedPattern.DEFAULTS,
  mask: Date,
  pattern: DefaultPattern,
  format: (date, masked) => {
    if (!date) return "";
    const day = String(date.getDate()).padStart(2, "0");
    const month = String(date.getMonth() + 1).padStart(2, "0");
    const year = date.getFullYear();
    return [day, month, year].join(".");
  },
  parse: (str, masked) => {
    const [day, month, year] = str.split(".").map(Number);
    return new Date(year, month - 1, day);
  }
};
IMask.MaskedDate = MaskedDate;

// ../node_modules/imask/esm/masked/dynamic.js
var MaskedDynamic = class _MaskedDynamic extends Masked {
  constructor(opts) {
    super({
      ..._MaskedDynamic.DEFAULTS,
      ...opts
    });
    this.currentMask = void 0;
  }
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    super._update(opts);
    if ("mask" in opts) {
      this.exposeMask = void 0;
      this.compiledMasks = Array.isArray(opts.mask) ? opts.mask.map((m) => {
        const {
          expose,
          ...maskOpts
        } = normalizeOpts(m);
        const masked = createMask({
          overwrite: this._overwrite,
          eager: this._eager,
          skipInvalid: this._skipInvalid,
          ...maskOpts
        });
        if (expose) this.exposeMask = masked;
        return masked;
      }) : [];
    }
  }
  _appendCharRaw(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    const details = this._applyDispatch(ch, flags);
    if (this.currentMask) {
      details.aggregate(this.currentMask._appendChar(ch, this.currentMaskFlags(flags)));
    }
    return details;
  }
  _applyDispatch(appended, flags, tail) {
    if (appended === void 0) {
      appended = "";
    }
    if (flags === void 0) {
      flags = {};
    }
    if (tail === void 0) {
      tail = "";
    }
    const prevValueBeforeTail = flags.tail && flags._beforeTailState != null ? flags._beforeTailState._value : this.value;
    const inputValue = this.rawInputValue;
    const insertValue = flags.tail && flags._beforeTailState != null ? flags._beforeTailState._rawInputValue : inputValue;
    const tailValue = inputValue.slice(insertValue.length);
    const prevMask = this.currentMask;
    const details = new ChangeDetails();
    const prevMaskState = prevMask == null ? void 0 : prevMask.state;
    this.currentMask = this.doDispatch(appended, {
      ...flags
    }, tail);
    if (this.currentMask) {
      if (this.currentMask !== prevMask) {
        this.currentMask.reset();
        if (insertValue) {
          this.currentMask.append(insertValue, {
            raw: true
          });
          details.tailShift = this.currentMask.value.length - prevValueBeforeTail.length;
        }
        if (tailValue) {
          details.tailShift += this.currentMask.append(tailValue, {
            raw: true,
            tail: true
          }).tailShift;
        }
      } else if (prevMaskState) {
        this.currentMask.state = prevMaskState;
      }
    }
    return details;
  }
  _appendPlaceholder() {
    const details = this._applyDispatch();
    if (this.currentMask) {
      details.aggregate(this.currentMask._appendPlaceholder());
    }
    return details;
  }
  _appendEager() {
    const details = this._applyDispatch();
    if (this.currentMask) {
      details.aggregate(this.currentMask._appendEager());
    }
    return details;
  }
  appendTail(tail) {
    const details = new ChangeDetails();
    if (tail) details.aggregate(this._applyDispatch("", {}, tail));
    return details.aggregate(this.currentMask ? this.currentMask.appendTail(tail) : super.appendTail(tail));
  }
  currentMaskFlags(flags) {
    var _flags$_beforeTailSta, _flags$_beforeTailSta2;
    return {
      ...flags,
      _beforeTailState: ((_flags$_beforeTailSta = flags._beforeTailState) == null ? void 0 : _flags$_beforeTailSta.currentMaskRef) === this.currentMask && ((_flags$_beforeTailSta2 = flags._beforeTailState) == null ? void 0 : _flags$_beforeTailSta2.currentMask) || flags._beforeTailState
    };
  }
  doDispatch(appended, flags, tail) {
    if (flags === void 0) {
      flags = {};
    }
    if (tail === void 0) {
      tail = "";
    }
    return this.dispatch(appended, this, flags, tail);
  }
  doValidate(flags) {
    return super.doValidate(flags) && (!this.currentMask || this.currentMask.doValidate(this.currentMaskFlags(flags)));
  }
  doPrepare(str, flags) {
    if (flags === void 0) {
      flags = {};
    }
    let [s, details] = super.doPrepare(str, flags);
    if (this.currentMask) {
      let currentDetails;
      [s, currentDetails] = super.doPrepare(s, this.currentMaskFlags(flags));
      details = details.aggregate(currentDetails);
    }
    return [s, details];
  }
  doPrepareChar(str, flags) {
    if (flags === void 0) {
      flags = {};
    }
    let [s, details] = super.doPrepareChar(str, flags);
    if (this.currentMask) {
      let currentDetails;
      [s, currentDetails] = super.doPrepareChar(s, this.currentMaskFlags(flags));
      details = details.aggregate(currentDetails);
    }
    return [s, details];
  }
  reset() {
    var _this$currentMask;
    (_this$currentMask = this.currentMask) == null || _this$currentMask.reset();
    this.compiledMasks.forEach((m) => m.reset());
  }
  get value() {
    return this.exposeMask ? this.exposeMask.value : this.currentMask ? this.currentMask.value : "";
  }
  set value(value) {
    if (this.exposeMask) {
      this.exposeMask.value = value;
      this.currentMask = this.exposeMask;
      this._applyDispatch();
    } else super.value = value;
  }
  get unmaskedValue() {
    return this.exposeMask ? this.exposeMask.unmaskedValue : this.currentMask ? this.currentMask.unmaskedValue : "";
  }
  set unmaskedValue(unmaskedValue) {
    if (this.exposeMask) {
      this.exposeMask.unmaskedValue = unmaskedValue;
      this.currentMask = this.exposeMask;
      this._applyDispatch();
    } else super.unmaskedValue = unmaskedValue;
  }
  get typedValue() {
    return this.exposeMask ? this.exposeMask.typedValue : this.currentMask ? this.currentMask.typedValue : "";
  }
  set typedValue(typedValue) {
    if (this.exposeMask) {
      this.exposeMask.typedValue = typedValue;
      this.currentMask = this.exposeMask;
      this._applyDispatch();
      return;
    }
    let unmaskedValue = String(typedValue);
    if (this.currentMask) {
      this.currentMask.typedValue = typedValue;
      unmaskedValue = this.currentMask.unmaskedValue;
    }
    this.unmaskedValue = unmaskedValue;
  }
  get displayValue() {
    return this.currentMask ? this.currentMask.displayValue : "";
  }
  get isComplete() {
    var _this$currentMask2;
    return Boolean((_this$currentMask2 = this.currentMask) == null ? void 0 : _this$currentMask2.isComplete);
  }
  get isFilled() {
    var _this$currentMask3;
    return Boolean((_this$currentMask3 = this.currentMask) == null ? void 0 : _this$currentMask3.isFilled);
  }
  remove(fromPos, toPos) {
    const details = new ChangeDetails();
    if (this.currentMask) {
      details.aggregate(this.currentMask.remove(fromPos, toPos)).aggregate(this._applyDispatch());
    }
    return details;
  }
  get state() {
    var _this$currentMask4;
    return {
      ...super.state,
      _rawInputValue: this.rawInputValue,
      compiledMasks: this.compiledMasks.map((m) => m.state),
      currentMaskRef: this.currentMask,
      currentMask: (_this$currentMask4 = this.currentMask) == null ? void 0 : _this$currentMask4.state
    };
  }
  set state(state) {
    const {
      compiledMasks,
      currentMaskRef,
      currentMask,
      ...maskedState
    } = state;
    if (compiledMasks) this.compiledMasks.forEach((m, mi) => m.state = compiledMasks[mi]);
    if (currentMaskRef != null) {
      this.currentMask = currentMaskRef;
      this.currentMask.state = currentMask;
    }
    super.state = maskedState;
  }
  extractInput(fromPos, toPos, flags) {
    return this.currentMask ? this.currentMask.extractInput(fromPos, toPos, flags) : "";
  }
  extractTail(fromPos, toPos) {
    return this.currentMask ? this.currentMask.extractTail(fromPos, toPos) : super.extractTail(fromPos, toPos);
  }
  doCommit() {
    if (this.currentMask) this.currentMask.doCommit();
    super.doCommit();
  }
  nearestInputPos(cursorPos, direction) {
    return this.currentMask ? this.currentMask.nearestInputPos(cursorPos, direction) : super.nearestInputPos(cursorPos, direction);
  }
  get overwrite() {
    return this.currentMask ? this.currentMask.overwrite : this._overwrite;
  }
  set overwrite(overwrite) {
    this._overwrite = overwrite;
  }
  get eager() {
    return this.currentMask ? this.currentMask.eager : this._eager;
  }
  set eager(eager) {
    this._eager = eager;
  }
  get skipInvalid() {
    return this.currentMask ? this.currentMask.skipInvalid : this._skipInvalid;
  }
  set skipInvalid(skipInvalid) {
    this._skipInvalid = skipInvalid;
  }
  get autofix() {
    return this.currentMask ? this.currentMask.autofix : this._autofix;
  }
  set autofix(autofix) {
    this._autofix = autofix;
  }
  maskEquals(mask) {
    return Array.isArray(mask) ? this.compiledMasks.every((m, mi) => {
      if (!mask[mi]) return;
      const {
        mask: oldMask,
        ...restOpts
      } = mask[mi];
      return objectIncludes(m, restOpts) && m.maskEquals(oldMask);
    }) : super.maskEquals(mask);
  }
  typedValueEquals(value) {
    var _this$currentMask5;
    return Boolean((_this$currentMask5 = this.currentMask) == null ? void 0 : _this$currentMask5.typedValueEquals(value));
  }
};
MaskedDynamic.DEFAULTS = {
  ...Masked.DEFAULTS,
  dispatch: (appended, masked, flags, tail) => {
    if (!masked.compiledMasks.length) return;
    const inputValue = masked.rawInputValue;
    const inputs = masked.compiledMasks.map((m, index) => {
      const isCurrent = masked.currentMask === m;
      const startInputPos = isCurrent ? m.displayValue.length : m.nearestInputPos(m.displayValue.length, DIRECTION.FORCE_LEFT);
      if (m.rawInputValue !== inputValue) {
        m.reset();
        m.append(inputValue, {
          raw: true
        });
      } else if (!isCurrent) {
        m.remove(startInputPos);
      }
      m.append(appended, masked.currentMaskFlags(flags));
      m.appendTail(tail);
      return {
        index,
        weight: m.rawInputValue.length,
        totalInputPositions: m.totalInputPositions(0, Math.max(startInputPos, m.nearestInputPos(m.displayValue.length, DIRECTION.FORCE_LEFT)))
      };
    });
    inputs.sort((i1, i2) => i2.weight - i1.weight || i2.totalInputPositions - i1.totalInputPositions);
    return masked.compiledMasks[inputs[0].index];
  }
};
IMask.MaskedDynamic = MaskedDynamic;

// ../node_modules/imask/esm/masked/enum.js
var MaskedEnum = class _MaskedEnum extends MaskedPattern {
  constructor(opts) {
    super({
      ..._MaskedEnum.DEFAULTS,
      ...opts
    });
  }
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    const {
      enum: enum_,
      ...eopts
    } = opts;
    if (enum_) {
      const lengths = enum_.map((e) => e.length);
      const requiredLength = Math.min(...lengths);
      const optionalLength = Math.max(...lengths) - requiredLength;
      eopts.mask = "*".repeat(requiredLength);
      if (optionalLength) eopts.mask += "[" + "*".repeat(optionalLength) + "]";
      this.enum = enum_;
    }
    super._update(eopts);
  }
  _appendCharRaw(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    const matchFrom = Math.min(this.nearestInputPos(0, DIRECTION.FORCE_RIGHT), this.value.length);
    const matches = this.enum.filter((e) => this.matchValue(e, this.unmaskedValue + ch, matchFrom));
    if (matches.length) {
      if (matches.length === 1) {
        this._forEachBlocksInRange(0, this.value.length, (b, bi) => {
          const mch = matches[0][bi];
          if (bi >= this.value.length || mch === b.value) return;
          b.reset();
          b._appendChar(mch, flags);
        });
      }
      const d = super._appendCharRaw(matches[0][this.value.length], flags);
      if (matches.length === 1) {
        matches[0].slice(this.unmaskedValue.length).split("").forEach((mch) => d.aggregate(super._appendCharRaw(mch)));
      }
      return d;
    }
    return new ChangeDetails({
      skip: !this.isComplete
    });
  }
  extractTail(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    return new ContinuousTailDetails("", fromPos);
  }
  remove(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    if (fromPos === toPos) return new ChangeDetails();
    const matchFrom = Math.min(super.nearestInputPos(0, DIRECTION.FORCE_RIGHT), this.value.length);
    let pos;
    for (pos = fromPos; pos >= 0; --pos) {
      const matches = this.enum.filter((e) => this.matchValue(e, this.value.slice(matchFrom, pos), matchFrom));
      if (matches.length > 1) break;
    }
    const details = super.remove(pos, toPos);
    details.tailShift += pos - fromPos;
    return details;
  }
  get isComplete() {
    return this.enum.indexOf(this.value) >= 0;
  }
};
MaskedEnum.DEFAULTS = {
  ...MaskedPattern.DEFAULTS,
  matchValue: (estr, istr, matchFrom) => estr.indexOf(istr, matchFrom) === matchFrom
};
IMask.MaskedEnum = MaskedEnum;

// ../node_modules/imask/esm/masked/function.js
var MaskedFunction = class extends Masked {
  /** */
  /** Enable characters overwriting */
  /** */
  /** */
  /** */
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    super._update({
      ...opts,
      validate: opts.mask
    });
  }
};
IMask.MaskedFunction = MaskedFunction;

// ../node_modules/imask/esm/masked/number.js
var _MaskedNumber;
var MaskedNumber = class _MaskedNumber2 extends Masked {
  /** Single char */
  /** Single char */
  /** Array of single chars */
  /** */
  /** */
  /** Digits after point */
  /** Flag to remove leading and trailing zeros in the end of editing */
  /** Flag to pad trailing zeros after point in the end of editing */
  /** Enable characters overwriting */
  /** */
  /** */
  /** */
  /** Format typed value to string */
  /** Parse string to get typed value */
  constructor(opts) {
    super({
      ..._MaskedNumber2.DEFAULTS,
      ...opts
    });
  }
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    super._update(opts);
    this._updateRegExps();
  }
  _updateRegExps() {
    const start = "^" + (this.allowNegative ? "[+|\\-]?" : "");
    const mid = "\\d*";
    const end = (this.scale ? "(" + escapeRegExp(this.radix) + "\\d{0," + this.scale + "})?" : "") + "$";
    this._numberRegExp = new RegExp(start + mid + end);
    this._mapToRadixRegExp = new RegExp("[" + this.mapToRadix.map(escapeRegExp).join("") + "]", "g");
    this._thousandsSeparatorRegExp = new RegExp(escapeRegExp(this.thousandsSeparator), "g");
  }
  _removeThousandsSeparators(value) {
    return value.replace(this._thousandsSeparatorRegExp, "");
  }
  _insertThousandsSeparators(value) {
    const parts = value.split(this.radix);
    parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, this.thousandsSeparator);
    return parts.join(this.radix);
  }
  doPrepareChar(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    const [prepCh, details] = super.doPrepareChar(this._removeThousandsSeparators(this.scale && this.mapToRadix.length && /*
      radix should be mapped when
      1) input is done from keyboard = flags.input && flags.raw
      2) unmasked value is set = !flags.input && !flags.raw
      and should not be mapped when
      1) value is set = flags.input && !flags.raw
      2) raw value is set = !flags.input && flags.raw
    */
    (flags.input && flags.raw || !flags.input && !flags.raw) ? ch.replace(this._mapToRadixRegExp, this.radix) : ch), flags);
    if (ch && !prepCh) details.skip = true;
    if (prepCh && !this.allowPositive && !this.value && prepCh !== "-") details.aggregate(this._appendChar("-"));
    return [prepCh, details];
  }
  _separatorsCount(to, extendOnSeparators) {
    if (extendOnSeparators === void 0) {
      extendOnSeparators = false;
    }
    let count = 0;
    for (let pos = 0; pos < to; ++pos) {
      if (this._value.indexOf(this.thousandsSeparator, pos) === pos) {
        ++count;
        if (extendOnSeparators) to += this.thousandsSeparator.length;
      }
    }
    return count;
  }
  _separatorsCountFromSlice(slice) {
    if (slice === void 0) {
      slice = this._value;
    }
    return this._separatorsCount(this._removeThousandsSeparators(slice).length, true);
  }
  extractInput(fromPos, toPos, flags) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    [fromPos, toPos] = this._adjustRangeWithSeparators(fromPos, toPos);
    return this._removeThousandsSeparators(super.extractInput(fromPos, toPos, flags));
  }
  _appendCharRaw(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    const prevBeforeTailValue = flags.tail && flags._beforeTailState ? flags._beforeTailState._value : this._value;
    const prevBeforeTailSeparatorsCount = this._separatorsCountFromSlice(prevBeforeTailValue);
    this._value = this._removeThousandsSeparators(this.value);
    const oldValue = this._value;
    this._value += ch;
    const num = this.number;
    let accepted = !isNaN(num);
    let skip = false;
    if (accepted) {
      let fixedNum;
      if (this.min != null && this.min < 0 && this.number < this.min) fixedNum = this.min;
      if (this.max != null && this.max > 0 && this.number > this.max) fixedNum = this.max;
      if (fixedNum != null) {
        if (this.autofix) {
          this._value = this.format(fixedNum, this).replace(_MaskedNumber2.UNMASKED_RADIX, this.radix);
          skip || (skip = oldValue === this._value && !flags.tail);
        } else {
          accepted = false;
        }
      }
      accepted && (accepted = Boolean(this._value.match(this._numberRegExp)));
    }
    let appendDetails;
    if (!accepted) {
      this._value = oldValue;
      appendDetails = new ChangeDetails();
    } else {
      appendDetails = new ChangeDetails({
        inserted: this._value.slice(oldValue.length),
        rawInserted: skip ? "" : ch,
        skip
      });
    }
    this._value = this._insertThousandsSeparators(this._value);
    const beforeTailValue = flags.tail && flags._beforeTailState ? flags._beforeTailState._value : this._value;
    const beforeTailSeparatorsCount = this._separatorsCountFromSlice(beforeTailValue);
    appendDetails.tailShift += (beforeTailSeparatorsCount - prevBeforeTailSeparatorsCount) * this.thousandsSeparator.length;
    return appendDetails;
  }
  _findSeparatorAround(pos) {
    if (this.thousandsSeparator) {
      const searchFrom = pos - this.thousandsSeparator.length + 1;
      const separatorPos = this.value.indexOf(this.thousandsSeparator, searchFrom);
      if (separatorPos <= pos) return separatorPos;
    }
    return -1;
  }
  _adjustRangeWithSeparators(from, to) {
    const separatorAroundFromPos = this._findSeparatorAround(from);
    if (separatorAroundFromPos >= 0) from = separatorAroundFromPos;
    const separatorAroundToPos = this._findSeparatorAround(to);
    if (separatorAroundToPos >= 0) to = separatorAroundToPos + this.thousandsSeparator.length;
    return [from, to];
  }
  remove(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    [fromPos, toPos] = this._adjustRangeWithSeparators(fromPos, toPos);
    const valueBeforePos = this.value.slice(0, fromPos);
    const valueAfterPos = this.value.slice(toPos);
    const prevBeforeTailSeparatorsCount = this._separatorsCount(valueBeforePos.length);
    this._value = this._insertThousandsSeparators(this._removeThousandsSeparators(valueBeforePos + valueAfterPos));
    const beforeTailSeparatorsCount = this._separatorsCountFromSlice(valueBeforePos);
    return new ChangeDetails({
      tailShift: (beforeTailSeparatorsCount - prevBeforeTailSeparatorsCount) * this.thousandsSeparator.length
    });
  }
  nearestInputPos(cursorPos, direction) {
    if (!this.thousandsSeparator) return cursorPos;
    switch (direction) {
      case DIRECTION.NONE:
      case DIRECTION.LEFT:
      case DIRECTION.FORCE_LEFT: {
        const separatorAtLeftPos = this._findSeparatorAround(cursorPos - 1);
        if (separatorAtLeftPos >= 0) {
          const separatorAtLeftEndPos = separatorAtLeftPos + this.thousandsSeparator.length;
          if (cursorPos < separatorAtLeftEndPos || this.value.length <= separatorAtLeftEndPos || direction === DIRECTION.FORCE_LEFT) {
            return separatorAtLeftPos;
          }
        }
        break;
      }
      case DIRECTION.RIGHT:
      case DIRECTION.FORCE_RIGHT: {
        const separatorAtRightPos = this._findSeparatorAround(cursorPos);
        if (separatorAtRightPos >= 0) {
          return separatorAtRightPos + this.thousandsSeparator.length;
        }
      }
    }
    return cursorPos;
  }
  doCommit() {
    if (this.value) {
      const number = this.number;
      let validnum = number;
      if (this.min != null) validnum = Math.max(validnum, this.min);
      if (this.max != null) validnum = Math.min(validnum, this.max);
      if (validnum !== number) this.unmaskedValue = this.format(validnum, this);
      let formatted = this.value;
      if (this.normalizeZeros) formatted = this._normalizeZeros(formatted);
      if (this.padFractionalZeros && this.scale > 0) formatted = this._padFractionalZeros(formatted);
      this._value = formatted;
    }
    super.doCommit();
  }
  _normalizeZeros(value) {
    const parts = this._removeThousandsSeparators(value).split(this.radix);
    parts[0] = parts[0].replace(/^(\D*)(0*)(\d*)/, (match, sign, zeros, num) => sign + num);
    if (value.length && !/\d$/.test(parts[0])) parts[0] = parts[0] + "0";
    if (parts.length > 1) {
      parts[1] = parts[1].replace(/0*$/, "");
      if (!parts[1].length) parts.length = 1;
    }
    return this._insertThousandsSeparators(parts.join(this.radix));
  }
  _padFractionalZeros(value) {
    if (!value) return value;
    const parts = value.split(this.radix);
    if (parts.length < 2) parts.push("");
    parts[1] = parts[1].padEnd(this.scale, "0");
    return parts.join(this.radix);
  }
  doSkipInvalid(ch, flags, checkTail) {
    if (flags === void 0) {
      flags = {};
    }
    const dropFractional = this.scale === 0 && ch !== this.thousandsSeparator && (ch === this.radix || ch === _MaskedNumber2.UNMASKED_RADIX || this.mapToRadix.includes(ch));
    return super.doSkipInvalid(ch, flags, checkTail) && !dropFractional;
  }
  get unmaskedValue() {
    return this._removeThousandsSeparators(this._normalizeZeros(this.value)).replace(this.radix, _MaskedNumber2.UNMASKED_RADIX);
  }
  set unmaskedValue(unmaskedValue) {
    super.unmaskedValue = unmaskedValue;
  }
  get typedValue() {
    return this.parse(this.unmaskedValue, this);
  }
  set typedValue(n) {
    this.rawInputValue = this.format(n, this).replace(_MaskedNumber2.UNMASKED_RADIX, this.radix);
  }
  /** Parsed Number */
  get number() {
    return this.typedValue;
  }
  set number(number) {
    this.typedValue = number;
  }
  get allowNegative() {
    return this.min != null && this.min < 0 || this.max != null && this.max < 0;
  }
  get allowPositive() {
    return this.min != null && this.min > 0 || this.max != null && this.max > 0;
  }
  typedValueEquals(value) {
    return (super.typedValueEquals(value) || _MaskedNumber2.EMPTY_VALUES.includes(value) && _MaskedNumber2.EMPTY_VALUES.includes(this.typedValue)) && !(value === 0 && this.value === "");
  }
};
_MaskedNumber = MaskedNumber;
MaskedNumber.UNMASKED_RADIX = ".";
MaskedNumber.EMPTY_VALUES = [...Masked.EMPTY_VALUES, 0];
MaskedNumber.DEFAULTS = {
  ...Masked.DEFAULTS,
  mask: Number,
  radix: ",",
  thousandsSeparator: "",
  mapToRadix: [_MaskedNumber.UNMASKED_RADIX],
  min: Number.MIN_SAFE_INTEGER,
  max: Number.MAX_SAFE_INTEGER,
  scale: 2,
  normalizeZeros: true,
  padFractionalZeros: false,
  parse: Number,
  format: (n) => n.toLocaleString("en-US", {
    useGrouping: false,
    maximumFractionDigits: 20
  })
};
IMask.MaskedNumber = MaskedNumber;

// ../node_modules/imask/esm/masked/pipe.js
var PIPE_TYPE = {
  MASKED: "value",
  UNMASKED: "unmaskedValue",
  TYPED: "typedValue"
};
function createPipe(arg, from, to) {
  if (from === void 0) {
    from = PIPE_TYPE.MASKED;
  }
  if (to === void 0) {
    to = PIPE_TYPE.MASKED;
  }
  const masked = createMask(arg);
  return (value) => masked.runIsolated((m) => {
    m[from] = value;
    return m[to];
  });
}
function pipe(value, mask, from, to) {
  return createPipe(mask, from, to)(value);
}
IMask.PIPE_TYPE = PIPE_TYPE;
IMask.createPipe = createPipe;
IMask.pipe = pipe;

// ../node_modules/imask/esm/masked/repeat.js
var RepeatBlock = class extends MaskedPattern {
  get repeatFrom() {
    var _ref;
    return (_ref = Array.isArray(this.repeat) ? this.repeat[0] : this.repeat === Infinity ? 0 : this.repeat) != null ? _ref : 0;
  }
  get repeatTo() {
    var _ref2;
    return (_ref2 = Array.isArray(this.repeat) ? this.repeat[1] : this.repeat) != null ? _ref2 : Infinity;
  }
  constructor(opts) {
    super(opts);
  }
  updateOptions(opts) {
    super.updateOptions(opts);
  }
  _update(opts) {
    var _ref3, _ref4, _this$_blocks;
    const {
      repeat,
      ...blockOpts
    } = normalizeOpts(opts);
    this._blockOpts = Object.assign({}, this._blockOpts, blockOpts);
    const block = createMask(this._blockOpts);
    this.repeat = (_ref3 = (_ref4 = repeat != null ? repeat : block.repeat) != null ? _ref4 : this.repeat) != null ? _ref3 : Infinity;
    super._update({
      mask: "m".repeat(Math.max(this.repeatTo === Infinity && ((_this$_blocks = this._blocks) == null ? void 0 : _this$_blocks.length) || 0, this.repeatFrom)),
      blocks: {
        m: block
      },
      eager: block.eager,
      overwrite: block.overwrite,
      skipInvalid: block.skipInvalid,
      lazy: block.lazy,
      placeholderChar: block.placeholderChar,
      displayChar: block.displayChar
    });
  }
  _allocateBlock(bi) {
    if (bi < this._blocks.length) return this._blocks[bi];
    if (this.repeatTo === Infinity || this._blocks.length < this.repeatTo) {
      this._blocks.push(createMask(this._blockOpts));
      this.mask += "m";
      return this._blocks[this._blocks.length - 1];
    }
  }
  _appendCharRaw(ch, flags) {
    if (flags === void 0) {
      flags = {};
    }
    const details = new ChangeDetails();
    for (
      let bi = (_this$_mapPosToBlock$ = (_this$_mapPosToBlock = this._mapPosToBlock(this.displayValue.length)) == null ? void 0 : _this$_mapPosToBlock.index) != null ? _this$_mapPosToBlock$ : Math.max(this._blocks.length - 1, 0), block, allocated;
      // try to get a block or
      // try to allocate a new block if not allocated already
      block = (_this$_blocks$bi = this._blocks[bi]) != null ? _this$_blocks$bi : allocated = !allocated && this._allocateBlock(bi);
      ++bi
    ) {
      var _this$_mapPosToBlock$, _this$_mapPosToBlock, _this$_blocks$bi, _flags$_beforeTailSta;
      const blockDetails = block._appendChar(ch, {
        ...flags,
        _beforeTailState: (_flags$_beforeTailSta = flags._beforeTailState) == null || (_flags$_beforeTailSta = _flags$_beforeTailSta._blocks) == null ? void 0 : _flags$_beforeTailSta[bi]
      });
      if (blockDetails.skip && allocated) {
        this._blocks.pop();
        this.mask = this.mask.slice(1);
        break;
      }
      details.aggregate(blockDetails);
      if (blockDetails.consumed) break;
    }
    return details;
  }
  _trimEmptyTail(fromPos, toPos) {
    var _this$_mapPosToBlock2, _this$_mapPosToBlock3;
    if (fromPos === void 0) {
      fromPos = 0;
    }
    const firstBlockIndex = Math.max(((_this$_mapPosToBlock2 = this._mapPosToBlock(fromPos)) == null ? void 0 : _this$_mapPosToBlock2.index) || 0, this.repeatFrom, 0);
    let lastBlockIndex;
    if (toPos != null) lastBlockIndex = (_this$_mapPosToBlock3 = this._mapPosToBlock(toPos)) == null ? void 0 : _this$_mapPosToBlock3.index;
    if (lastBlockIndex == null) lastBlockIndex = this._blocks.length - 1;
    let removeCount = 0;
    for (let blockIndex = lastBlockIndex; firstBlockIndex <= blockIndex; --blockIndex, ++removeCount) {
      if (this._blocks[blockIndex].unmaskedValue) break;
    }
    if (removeCount) {
      this._blocks.splice(lastBlockIndex - removeCount + 1, removeCount);
      this.mask = this.mask.slice(removeCount);
    }
  }
  reset() {
    super.reset();
    this._trimEmptyTail();
  }
  remove(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos === void 0) {
      toPos = this.displayValue.length;
    }
    const removeDetails = super.remove(fromPos, toPos);
    this._trimEmptyTail(fromPos, toPos);
    return removeDetails;
  }
  totalInputPositions(fromPos, toPos) {
    if (fromPos === void 0) {
      fromPos = 0;
    }
    if (toPos == null && this.repeatTo === Infinity) return Infinity;
    return super.totalInputPositions(fromPos, toPos);
  }
  get state() {
    return super.state;
  }
  set state(state) {
    this._blocks.length = state._blocks.length;
    this.mask = this.mask.slice(0, this._blocks.length);
    super.state = state;
  }
};
IMask.RepeatBlock = RepeatBlock;

// ../node_modules/imask/esm/index.js
try {
  globalThis.IMask = IMask;
} catch {
}

// js/hooks/_currency_input.js
var currency_input_default = {
  mounted() {
    this.maskedInput = this.el.querySelector("[data-masked-input]");
    this.hiddenInput = this.el.querySelector("[data-hidden-input]");
    this.initializeMask();
  },
  initializeMask() {
    const maskPattern = this.el.dataset.maskPattern;
    if (!maskPattern) {
      console.error("You must provide a mask pattern in the data-masked-pattern attribute.");
      return;
    }
    this.maskOptions = {
      mask: maskPattern,
      lazy: false,
      blocks: {
        num: {
          mask: Number,
          thousandsSeparator: this.el.dataset.thousandsSeparator,
          radix: this.el.dataset.radix
        }
      }
    };
    this.mask = IMask(this.maskedInput, this.maskOptions);
    this.mask.unmaskedValue = this.rawValue(this.hiddenInput.value);
    this.mask.on("accept", this.handleMaskChange.bind(this));
  },
  updated() {
    this.handleMaskChange();
  },
  handleMaskChange() {
    this.hiddenInput.value = this.rawValue(this.mask.value);
  },
  destroyed() {
    this.mask.destroy();
  },
  rawValue(value) {
    const thousandsSeparator = this.el.dataset.thousandsSeparator;
    const unitless = value.replace(this.el.dataset.unit || "", "").trim();
    return thousandsSeparator ? unitless.replaceAll(thousandsSeparator, "") : unitless;
  }
};
/*! Licenses of the third-party packages in this bundle

@floating-ui/core 1.8.0 (MIT)

MIT License

Copyright (c) 2021-present Floating UI contributors

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

@floating-ui/dom 1.8.0 (MIT)

MIT License

Copyright (c) 2021-present Floating UI contributors

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

@floating-ui/utils 0.2.12 (MIT)

MIT License

Copyright (c) 2021-present Floating UI contributors

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

imask 7.6.1 (MIT)

MIT License

Copyright (c) 2016 uNmAnNeR

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
*/
//# sourceMappingURL=backpex.cjs.js.map
