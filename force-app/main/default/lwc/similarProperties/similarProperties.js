import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import {
    publish,
    subscribe,
    unsubscribe,
    MessageContext
} from 'lightning/messageService';
import PROPERTYSELECTEDMC from '@salesforce/messageChannel/PropertySelected__c';
import getSimilarProperties from '@salesforce/apex/PropertyController.getSimilarProperties';

export default class SimilarProperties extends NavigationMixin(
    LightningElement
) {
    propertyId;
    isRecordPage = false;

    @wire(MessageContext)
    messageContext;

    @wire(getSimilarProperties, { propertyId: '$propertyId' })
    similarProperties;

    @api
    get recordId() {
        return this.propertyId;
    }

    set recordId(value) {
        this.isRecordPage = true;
        this.propertyId = value;
    }

    get hasProperties() {
        return (
            this.similarProperties.data &&
            this.similarProperties.data.length > 0
        );
    }

    connectedCallback() {
        this.subscription = subscribe(
            this.messageContext,
            PROPERTYSELECTEDMC,
            (message) => {
                this.propertyId = message.propertyId;
            }
        );
    }

    disconnectedCallback() {
        unsubscribe(this.subscription);
        this.subscription = null;
    }

    handlePropertySelected(event) {
        const propertyId = event.detail;
        publish(this.messageContext, PROPERTYSELECTEDMC, { propertyId });
        if (this.isRecordPage) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: propertyId,
                    objectApiName: 'Property__c',
                    actionName: 'view'
                }
            });
        }
    }
}