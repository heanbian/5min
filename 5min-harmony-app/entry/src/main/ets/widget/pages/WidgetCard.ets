/**
 * 2×2 glance card: today / streak / remain + quick-start common scenes
 * (toilet / brush / washHands) or pause while running.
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
  @LocalStorageProp('startToilet') startToilet: string = '';
  @LocalStorageProp('startBrush') startBrush: string = '';
  @LocalStorageProp('startWash') startWash: string = '';
  @LocalStorageProp('pauseLabel') pauseLabel: string = '';

  private openApp(scene: string, start: boolean, pause: boolean): void {
    const sid = scene.length > 0 ? scene : 'toilet';
    const params: Record<string, Object> = {
      'from': 'glance',
      'scene': sid
    };
    if (start) {
      params['start'] = '1';
    }
    if (pause) {
      params['pause'] = '1';
    }
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: params
    });
  }

  build() {
    Column({ space: 4 }) {
      Column({ space: 4 }) {
        if (this.brandTitle.length > 0) {
          Text(this.brandTitle)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor('#5F6F66')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }

        if (this.countLine.length > 0) {
          Text(this.countLine)
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1F2A24')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }

        if (this.running && this.remainLine.length > 0) {
          Text(this.remainLine)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor('#2F9A68')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        } else if (this.streakLine.length > 0) {
          Text(this.streakLine)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#2F9A68')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        const scene = this.tapScene.length > 0 ? this.tapScene : 'toilet';
        this.openApp(scene, false, false);
      })

      if (this.running) {
        Text(this.pauseLabel.length > 0 ? this.pauseLabel : 'Pause')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 7, bottom: 7 })
          .backgroundColor('#5F6F66')
          .borderRadius(8)
          .onClick(() => {
            const scene = this.tapScene.length > 0 ? this.tapScene : 'toilet';
            this.openApp(scene, false, true);
          })
      } else {
        Row({ space: 4 }) {
          Text(this.startToilet.length > 0 ? this.startToilet : 'toilet')
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .padding({ left: 4, right: 4, top: 5, bottom: 5 })
            .layoutWeight(1)
            .backgroundColor('#2F9A68')
            .borderRadius(8)
            .onClick(() => {
              this.openApp('toilet', true, false);
            })
          Text(this.startBrush.length > 0 ? this.startBrush : 'brush')
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .padding({ left: 4, right: 4, top: 5, bottom: 5 })
            .layoutWeight(1)
            .backgroundColor('#2F9A68')
            .borderRadius(8)
            .onClick(() => {
              this.openApp('brush', true, false);
            })
          Text(this.startWash.length > 0 ? this.startWash : 'wash')
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .padding({ left: 4, right: 4, top: 5, bottom: 5 })
            .layoutWeight(1)
            .backgroundColor('#2F9A68')
            .borderRadius(8)
            .onClick(() => {
              this.openApp('washHands', true, false);
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding(10)
    .justifyContent(FlexAlign.SpaceBetween)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor('#EEF6F1')
    .borderRadius(16)
  }
}
