/**
 * 2×2 glance card: today session count + streak + remain when timer is running.
 * Tap routes to EntryAbility with scene param (deep-link style).
 * Colors aligned with app.color.* brand tokens (widget cannot use $r in all runtimes).
 */
const CARD_STORAGE = new LocalStorage();

@Entry(CARD_STORAGE)
@Component
struct WidgetCard {
  @LocalStorageProp('todayCount') todayCount: number = 0;
  @LocalStorageProp('streakDays') streakDays: number = 0;
  @LocalStorageProp('remainText') remainText: string = '';
  @LocalStorageProp('running') running: boolean = false;
  @LocalStorageProp('brandTitle') brandTitle: string = '';
  @LocalStorageProp('countLine') countLine: string = '';
  @LocalStorageProp('streakLine') streakLine: string = '';
  @LocalStorageProp('remainLine') remainLine: string = '';
  @LocalStorageProp('tapOpen') tapOpen: string = '';
  @LocalStorageProp('tapScene') tapScene: string = 'toilet';

  build() {
    Column({ space: 4 }) {
      if (this.brandTitle.length > 0) {
        Text(this.brandTitle)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor('#5F6F66') // muted
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }

      if (this.countLine.length > 0) {
        Text(this.countLine)
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1F2A24') // ink
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }

      if (this.running && this.remainLine.length > 0) {
        Text(this.remainLine)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#2F9A68') // brand
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      } else if (this.streakLine.length > 0) {
        Text(this.streakLine)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#2F9A68') // brand
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }

      if (!this.running && this.tapOpen.length > 0) {
        Text(this.tapOpen)
          .fontSize(11)
          .fontColor('#5F6F66') // muted
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 2 })
      }
    }
    .width('100%')
    .height('100%')
    .padding(12)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor('#EEF6F1') // bg
    .borderRadius(16)
    .onClick(() => {
      const scene = this.tapScene.length > 0 ? this.tapScene : 'toilet';
      postCardAction(this, {
        action: 'router',
        abilityName: 'EntryAbility',
        params: {
          from: 'glance',
          scene: scene
        }
      });
    })
  }
}
